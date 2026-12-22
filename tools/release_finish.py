"""Verify cross-repository ancestry, then reconcile strictly owned temporary resources."""

from contextlib import ExitStack
import json
import os
import stat
import subprocess
from pathlib import Path
import time

import release_lifecycle as registry
from release_lifecycle import (
    branch,
    contains,
    digest,
    ensure,
    git,
    identity,
    load,
    locked,
    oid,
    remote_heads,
    report_path,
    roots,
    save,
    store,
    task_path,
    trees,
)


def assess_preflight(plan, candidate, path):
    """Bind the trusted native report to the exact inputs, before publishing the tag."""
    spec = plan["lifecycle"]["policy"]
    if not spec:
        return None
    ensure(path, "required project pre-tag checks missing")
    for name, peer in plan["lifecycle"]["repositories"].items():
        if name != "primary":
            reconcile(peer, peer["commit"])
    data = load(path)
    ensure(
        data["candidate"] == candidate
        and data["base"] == plan["refs"]["target"]
        and data["tag"] == plan["tag"]
        and data["environment"] == plan["environment"]
        and sorted(data["units"]) == sorted(plan["units"]),
        "pre-tag report scope mismatch",
    )
    ensure(
        type(data["observed_at"]) is int and 0 <= time.time() - data["observed_at"] <= 900,
        "stale pre-tag report",
    )
    for k in spec["pretag_checks"]:
        ensure(data["checks"].get(k) == "passed", "pre-tag check missing or failed: " + k)
    for k in spec.get("approval_pins", []):
        ensure(isinstance(data["pins"][k], str) and len(data["pins"][k]) == 64, "invalid pre-tag pin")
    fleet = spec.get("fleet", {})
    if fleet.get("unit") in plan["units"]:
        nodes = data.get("nodes", [])
        ensure(
            isinstance(nodes, list) and len(nodes) == len(set(nodes)) and len(nodes) >= fleet["minimum"],
            "incomplete fleet preflight",
        )
    return dict(
        candidate=candidate, pins=data.get("pins", {}), report=digest(data), nodes=data.get("nodes", [])
    )


def verify_scope(plan, candidate, approval, previous):
    scope = plan["lifecycle"]
    if scope["policy"]:
        proof = previous.get("preflight", {})
        ensure(
            proof.get("candidate") == candidate and proof.get("step") == "tag" and proof.get("report"),
            "no pre-tag evidence for candidate",
        )
        for k in scope["policy"].get("approval_pins", []):
            ensure(approval and proof["pins"][k] == approval.get(k), "approval changed after preflight: " + k)
    repos = scope["repositories"]
    for unit, key in (scope["policy"] or {}).get("service_map", {}).items():
        if unit in plan["units"]:
            ensure(
                approval["units"][unit]["mapped_sha"] == repos[key]["commit"],
                "service mapping changed: " + unit,
            )
    spec = scope["policy"] or {}
    for unit, link in spec.get("core_map", {}).items():
        if unit in plan["units"]:
            owner = repos[link["from"]]
            pin = git(owner["path"], "ls-tree", owner["commit"], "--", link["path"])
            expected = "160000 commit " + oid(approval["units"][unit]["core_sha"]) + "\t" + link["path"]
            ensure(pin == expected, "core mapping changed: " + unit)
    if spec.get("mapping_owner"):
        ws = repos[spec["mapping_owner"]]
        for unit in plan["units"]:
            mapped = oid(approval["units"][unit]["mapping"].split(":")[0])
            ensure(contains(ws["path"], mapped, ws["commit"]), "mapping is not based on frozen workspace")
            _, heads = live(ws)
            ensure(contains(ws["path"], heads[ws["target"]], mapped), "unpublished mapping")
            for link in spec["gitlinks"]:
                if link["to"] not in repos:
                    continue
                obj = git(ws["path"], "ls-tree", mapped, "--", link["path"])
                ensure(
                    obj == "160000 commit " + repos[link["to"]]["commit"] + "\t" + link["path"],
                    "mapping gitlink changed",
                )


def verify_fleet(manifest, record, receipt):
    rule = (manifest.get("policy") or {}).get("fleet", {})
    unit = rule.get("unit")
    if unit not in receipt["units"]:
        return
    rows = receipt.get(rule["collection"], {})
    ensure(
        isinstance(rows, dict)
        and set(rows) == set(record["preflight"]["nodes"])
        and len(rows) >= rule["minimum"],
        "runtime node set differs from preflight",
    )
    expected = receipt["units"][unit]
    for key, row in rows.items():
        ensure(
            row["instance"] == key
            and row["image"] == expected["running_artifact"]
            and row["revision"].startswith(expected["runtime_sha"] + "-")
            and row["state"] == "running"
            and row["accepting"] is True
            and row["handoff"] is True
            and row["config"]
            and row["invocation"]
            and row["task"],
            "missing running node evidence",
        )
    ensure(len({r["task"] for r in rows.values()}) == len(rows), "duplicate node receipt")


def live(repo):
    root = Path(repo["path"])
    ensure(str(roots(root)[1]) == repo["common"], "repository identity changed")
    endpoint, heads = remote_heads(root, repo["remote"])
    ensure(endpoint == repo["endpoint"], "repository endpoint changed")
    missing = []
    for name in repo["baseline"]:
        branch(root, name)
        if (
            name in heads
            and git(root, "cat-file", "-e", oid(heads[name]) + "^{commit}", allow=(0, 1, 128)) is None
        ):
            missing.append("refs/heads/" + name)
    if missing:
        # Download just the missing public tips. Do not update the operator's
        # branch, tracking refs, tags, submodules, worktree or FETCH_HEAD.
        git(
            root,
            "fetch",
            "--no-prune",
            "--no-tags",
            "--no-write-fetch-head",
            "--no-recurse-submodules",
            "--refmap=",
            repo["remote"],
            *missing,
        )
        endpoint, after = remote_heads(root, repo["remote"])
        ensure(
            endpoint == repo["endpoint"] and all(after.get(k) == heads.get(k) for k in repo["baseline"]),
            "target changed during evidence refresh",
        )
        heads = after
    for name, tip in repo["baseline"].items():
        ensure(contains(root, heads.get(name), tip), "mainline history missing or rewritten: " + name)
    return root, heads


def attempt_write(repo, *args):
    """Write once. The caller must always inspect the resulting state, even on success."""
    try:
        git(repo, *args)
    except (registry.GitFailure, subprocess.TimeoutExpired, OSError):
        # A timeout can mean the response was lost after the update.
        # Never replay a write based on transport state alone.
        return False
    return True


def reconcile(repo, candidate, backfill=False):
    root, heads = live(repo)
    stable, integration = repo["target"], repo["integration"]
    commit = repo["commit"] or candidate
    ensure(contains(root, heads[stable], commit), "stable branch missing release")
    before = heads[integration]
    if not contains(root, before, commit) and backfill and contains(root, commit, before):
        # Only a normal fast-forward. Never force, reset, or update a local checkout.
        attempt_write(
            root,
            "push",
            "--no-follow-tags",
            "--recurse-submodules=no",
            repo["remote"],
            commit + ":refs/heads/" + integration,
        )
        _, heads = live(repo)
        ensure(contains(root, heads[integration], before), "concurrent integration lost")
        ensure(contains(root, heads[stable], commit), "stable branch moved during backfill")
    return dict(
        target=heads[stable],
        integration=heads[integration],
        commit=commit,
        included=contains(root, heads[integration], commit),
    )


def local_tip(root, name):
    ref = "refs/heads/" + branch(root, name)
    ensure(git(root, "symbolic-ref", "-q", ref, allow=(0, 1)) is None, "symbolic branch")
    return git(root, "rev-parse", "--quiet", "--verify", ref, allow=(0, 1))


def link_pins(records):
    """Both ls-tree and ls-files --stage delimit the unquoted path with a tab."""
    result = {}
    for line in filter(None, records.split("\0")):
        header, name = line.split("\t", 1)
        mode, second, third = header.split()
        if mode == "160000":
            ensure(name not in result and (second == "commit" or third == "0"), "unmerged gitlink")
            result[name] = oid(third if second == "commit" else second)
    return result


def submodule_reason(path, gitdir, accepted):
    """Permit only untouched, unpopulated gitlinks in this linked checkout.

    Never recurse into, initialize, deinitialize, or modify a submodule. The main
    checkout can have a completely different set of initialized submodules.
    """
    if os.path.lexists(gitdir / "modules"):
        return "submodule_admin_data"
    try:
        index = link_pins(git(path, "ls-files", "--stage", "-z"))
        config = path / ".gitmodules"
        if not index and not os.path.lexists(config):
            return None
        if not index or not accepted or config.is_symlink() or not config.is_file():
            return "submodule_unverified"
        if git(path, "rev-parse", "HEAD:.gitmodules") != git(
            path, "rev-parse", oid(accepted) + ":.gitmodules"
        ):
            return "submodule_mapping_mismatch"
        for revision in ("HEAD", oid(accepted)):
            if link_pins(git(path, "ls-tree", "-rz", revision)) != index:
                return "submodule_pin_changed"
        # Read the tracked config as data, without loading any submodule URLs.
        entries = git(
            path,
            "config",
            "--no-includes",
            "-z",
            "--blob=HEAD:.gitmodules",
            "--get-regexp",
            r"^submodule\..+\.path$",
        )
        paths = [s.split("\n", 1)[1] for s in entries.split("\0") if s]
        if len(paths) != len(index) or set(paths) != set(index):
            return "submodule_mapping_mismatch"
        for name in index:
            parts = name.split("/")
            if any(p in ("", ".", "..") for p in parts) or "\\" in name or Path(name).anchor:
                return "submodule_unverified"
            slot = path
            for part in parts:
                slot = slot / part
                try:
                    mode = slot.lstat().st_mode
                except FileNotFoundError:
                    return "submodule_slot_missing"
                if not stat.S_ISDIR(mode) or slot.is_symlink() or slot.resolve() != slot:
                    return "submodule_unsafe_path"
            else:
                if any(slot.iterdir()):
                    return "submodule_populated"
    except registry.FAILURES:
        return "submodule_unverified"
    return None


def worktree_reason(path, row, entries, accepted=None):
    if not path or (not path.exists() and not path.is_symlink()):
        return None
    if not row["identity"] or path.is_symlink() or identity(path) != row["identity"]:
        return "path_reused"
    tree = next((x for x in entries if x["worktree"] == str(path)), None)
    if not tree or tree.get("branch") != "refs/heads/" + row["branch"] or tree.get("HEAD") != row["tip"]:
        return "detached_or_reassigned"
    if tree == entries[0] or Path.cwd().is_relative_to(path) or "locked" in tree or "prunable" in tree:
        return "protected_worktree"
    gitdir = Path(git(path, "rev-parse", "--absolute-git-dir"))
    if (
        not (path / ".git").is_file()
        or (path / ".git").is_symlink()
        or gitdir.parent != roots(path)[1] / "worktrees"
    ):
        return "worktree_identity_changed"
    if git(path, "rev-parse", "HEAD") != row["tip"] or git(
        path, "symbolic-ref", "-q", "HEAD", allow=(0, 1)
    ) != tree.get("branch"):
        return "detached_or_reassigned"
    if any(
        (gitdir / name).exists()
        for name in (
            "MERGE_HEAD",
            "REBASE_HEAD",
            "CHERRY_PICK_HEAD",
            "REVERT_HEAD",
            "rebase-merge",
            "rebase-apply",
            "sequencer",
            "index.lock",
            "BISECT_START",
        )
    ):
        return "operation_active"
    if any(
        line.startswith("S ") or line[:1].islower() for line in git(path, "ls-files", "-v", "-z").split("\0")
    ):
        return "hidden_index_entries"
    submodule = submodule_reason(path, gitdir, accepted)
    if submodule:
        return submodule
    changes = git(
        path,
        "status",
        "--porcelain=v1",
        "--no-renames",
        "-z",
        "--untracked-files=all",
        "--ignored=matching",
        "--ignore-submodules=none",
    )
    if changes:
        paths = [s[3:] for s in changes.split("\0") if s]
        generated = {
            ".tic-rules.local",
            ".tic-rules.lock",
            ".cursorrules",
            ".windsurfrules",
            ".rules/team-intelligence-center.md",
        }
        if "AGENTS.md" in paths and (path / "AGENTS.md").is_file() and not (path / "AGENTS.md").is_symlink():

            def outside(text):
                first, sep, rest = text.partition("<!-- TIC_LIGHT_AUTOMATION_BEGIN -->")
                _, end, last = rest.partition("<!-- TIC_LIGHT_AUTOMATION_END -->")
                return (first, last) if sep and end else None

            original = outside(git(path, "show", "HEAD:AGENTS.md", allow=(0, 128)) or "")
            if original and outside((path / "AGENTS.md").read_text().rstrip("\n")) == original:
                generated.add("AGENTS.md")
        return "rule_files_review" if set(paths) <= generated else "dirty_or_ignored"
    return None


def examine(repo, row, commit):
    root, heads = live(repo)
    name = row["branch"]
    local = local_tip(root, name)
    remote = heads.get(name)
    entries = trees(root)
    held = [x for x in entries if x.get("branch") == "refs/heads/" + name]
    path = Path(row["worktree"]) if row["worktree"] else None
    exists = bool(path and (path.exists() or path.is_symlink()))
    if path and any(t["worktree"] == str(path) for t in entries) and not exists:
        return "registered_path_unavailable"
    if not any([local, remote, held, exists]):
        return "absent"
    if name in {*registry.PROTECTED, repo["target"], repo["integration"]} or not name.startswith(
        registry.TEMP
    ):
        return "protected_branch"
    advertised = git(root, "ls-remote", "--symref", repo["remote"], "HEAD")
    if ("ref: refs/heads/" + name + "\tHEAD") in advertised.splitlines():
        return "remote_default"
    remote_head = git(root, "symbolic-ref", "-q", "refs/remotes/" + repo["remote"] + "/HEAD", allow=(0, 1))
    if remote_head == "refs/remotes/" + repo["remote"] + "/" + name:
        return "remote_default"
    if local and local != row["tip"] or remote and remote != row["remote_tip"]:
        return "tip_changed"
    if any(not contains(root, commit, t) for t in (local, remote) if t):
        return "unique_commits"
    if local and remote and local != remote:
        return "local_remote_diverged"
    if held and (len(held) != 1 or held[0]["worktree"] != row["worktree"] or not exists):
        return "occupied"
    if exists and (path.is_symlink() or path.resolve() != path or roots(path)[1] != Path(repo["common"])):
        return "worktree_identity_changed"
    reason = worktree_reason(path, row, entries, commit)
    if reason:
        return reason
    owners = [load(p) for p in store(root).glob("task-*.json")]
    active = [r for r in owners if not r.get("closed") and r["branch"] == name]
    if not row["id"] or len(active) != 1 or active[0]["id"] != row["id"]:
        return "ownership_unconfirmed"
    if any(
        not other.get("closed") and not other.get("ready") and row["id"] in other.get("related", [])
        for other in owners
    ):
        return "active_dependency"
    current = active[0]
    if not current["ready"] or any(
        row[k] != current[k] for k in ("worktree", "identity", "tip", "related", "base")
    ):
        return "active_or_changed"
    return "eligible"


def remove(repo, row, commit, verify):
    root = Path(repo["path"])
    name = row["branch"]
    ref = "refs/heads/" + name
    for step in ("tree", "remote", "local"):
        verify()
        reason = examine(repo, row, commit)
        if reason != "eligible":
            return reason
        if step == "tree" and row["worktree"] and Path(row["worktree"]).exists():
            attempt_write(root, "worktree", "remove", "--", row["worktree"])
            if os.path.lexists(row["worktree"]) or any(t["worktree"] == row["worktree"] for t in trees(root)):
                return "worktree_removal_unconfirmed"
        if step == "remote" and row["remote_tip"]:
            _, heads = live(repo)
            if heads.get(name):
                ensure(heads[name] == row["remote_tip"], "remote tip changed")
                attempt_write(
                    root,
                    "push",
                    "--no-follow-tags",
                    "--recurse-submodules=no",
                    "--force-with-lease=" + ref + ":" + oid(row["remote_tip"]),
                    repo["remote"],
                    ":" + ref,
                )
                remaining = live(repo)[1].get(name)
                if remaining:
                    return "tip_changed" if remaining != row["remote_tip"] else "remote_removal_unconfirmed"
        if step == "local" and local_tip(root, name):
            if name in live(repo)[1]:
                return "remote_reappeared"
            ensure(not any(t.get("branch") == ref for t in trees(root)), "worktree occupied")
            attempt_write(root, "update-ref", "--no-deref", "-d", ref, oid(row["tip"]))
            remaining = local_tip(root, name)
            if remaining:
                return "tip_changed" if remaining != row["tip"] else "local_removal_unconfirmed"
    return examine(repo, row, commit)


def check_clearance(path, scope, operation):
    ensure(path, "fresh operator evidence required")
    proof = load(path)
    ensure(
        proof["scope"] == scope and proof.get(operation) is True, "operation not authorized for this scope"
    )
    ensure(
        type(proof["observed_at"]) is int and 0 <= time.time() - proof["observed_at"] <= 600,
        "expired clearance",
    )
    ensure(
        all(
            proof.get(k) is True
            for k in ("sessions_clear", "pipelines_clear", "prs_clear", "consumers_clear")
        ),
        "another task or consumer may be using this release",
    )
    ensure(
        isinstance(proof.get("evidence"), str) and proof["evidence"].strip(),
        "external check evidence missing",
    )


def verify_tag(plan, candidate, tag_object):
    ref = "refs/tags/" + plan["tag"]
    live_refs = git(".", "ls-remote", plan["remote"], ref, ref + "^{}")
    refs = {key: value for value, key in (line.split("\t") for line in live_refs.splitlines())}
    ensure(refs.get(ref) == tag_object and refs.get(ref + "^{}") == candidate, "release tag changed")


def finish(plan, candidate, tag_object, record, args):
    scope = plan["lifecycle"]
    repos = scope["repositories"]
    key = digest([scope, candidate, tag_object, record["receipt"]])
    result = dict(stage="closeout_pending", scope=key, repositories={}, resources=[])
    retained = {(v["repository"], v["branch"]): v for v in record.get("retained", [])}
    if args.retain:
        retained = {}
        decision = load(args.retain)
        ensure(decision["scope"] == key, "retention belongs to a different release")
        for entry in decision["retain"]:
            ensure(
                all(
                    isinstance(entry.get(k), str) and entry[k].strip()
                    for k in ("repository", "branch", "owner", "reason", "review", "authority")
                ),
                "explicit owner, reason, review and authority required",
            )
            ident = (entry["repository"], entry["branch"])
            ensure(
                ident not in retained
                and any(row["branch"] == ident[1] for row in repos[ident[0]]["resources"]),
                "unknown or repeated retention",
            )
            retained[ident] = entry
    result["retained"] = list(retained.values())

    def verify():
        check_clearance(args.clearance, key, "cleanup")
        verify_tag(plan, candidate, tag_object)
        for name, repo in repos.items():
            ensure(reconcile(repo, candidate)["included"], "integration changed: " + name)

    if args.apply or args.backfill:
        ensure(plan["scope"] != "selected", "partial delivery needs separate scope review")
        verify_tag(plan, candidate, tag_object)
        for op, enabled in [("cleanup", args.apply), ("backfill", args.backfill)]:
            if enabled:
                check_clearance(args.clearance, key, op)
    # Never begin cross-repo cleanup while a required repository is unverified.
    for name, repo in repos.items():
        result["repositories"][name] = reconcile(repo, candidate)
    if args.backfill:
        for name, repo in repos.items():
            if not result["repositories"][name]["included"]:
                check_clearance(args.clearance, key, "backfill")
                verify_tag(plan, candidate, tag_object)
                result["repositories"][name] = reconcile(repo, candidate, True)

    def confirm():
        verify_tag(plan, candidate, tag_object)
        ensure(all(reconcile(r, candidate)["included"] for r in repos.values()), "mainline changed")

    return settle_resources(repos, candidate, result, retained, args.apply, verify, confirm)


def settle_resources(repos, candidate, result, retained, apply, verify, confirm):
    """Shared ownership, readback and cleanup for releases and non-deploying PRs."""
    integrated = all(v["included"] for v in result["repositories"].values())
    for name, repo in repos.items():
        commit = repo["commit"] or candidate
        for row in repo["resources"]:
            status = examine(repo, row, commit)
            if status != "absent" and (name, row["branch"]) in retained:
                status = "retained"
            if integrated and status == "eligible" and apply:
                status = remove(repo, row, commit, verify)
            result["resources"].append(
                dict(
                    repository=name,
                    task=row["id"],
                    branch=row["branch"],
                    worktree=row["worktree"],
                    reason=status,
                )
            )
            if status == "absent" and integrated and row["id"] and apply:
                path = task_path(repo["path"], row["id"])
                item = load(path)
                if item["tip"] == row["tip"] and item["ready"]:
                    save(path, dict(item, closed=True))
    if integrated and all(r["reason"] in ("absent", "retained") for r in result["resources"]):
        confirm()
        for name, repo in repos.items():
            for row in repo["resources"]:
                if (name, row["branch"]) not in retained:
                    ensure(examine(repo, row, repo["commit"] or candidate) == "absent", "resource reappeared")
        result["stage"] = "completed"
    return result


def revisit(repo):
    """Re-read old resources on task/release entry, never replay expired write authority."""
    items = []
    for record in registry.pending(repo):
        view = dict(tag=record["tag"], stage=record["stage"], plan=record["plan"])
        try:
            if record.get("receipt") and record["stage"] != "deployed":
                plan = load(Path(record["plan"]))
                ensure(digest(plan) == record["plan_hash"], "changed plan")
                candidate = record["candidate"]
                verify_tag(plan, candidate, record["tag_object"])
                view["remaining"] = []
                for name, entry in plan["lifecycle"]["repositories"].items():
                    result = reconcile(entry, candidate)
                    if not result["included"]:
                        view["remaining"].append([name, "back_merge"])
                    for row in entry["resources"]:
                        reason = examine(entry, row, result["commit"])
                        if reason != "absent":
                            view["remaining"].append([name, row["branch"], reason])
                view["next"] = "resume" if view["remaining"] else "reverify_receipt"
        except registry.FAILURES:
            view["next"] = "reconcile_evidence"
        items.append(view)
    from merge_closeout import pending_merges

    return items + pending_merges(repo)


def initialize(plan, args):
    scope = plan["lifecycle"]
    destination = report_path(".", scope)
    with locked(destination.parent):
        ensure(not destination.exists(), "existing tag record, resume the registered plan")
        registry.ensure(not args.plan.is_symlink(), "linked plan")
        with args.plan.open("x", encoding="utf8") as stream:
            json.dump(plan, stream, indent=2)
        save(
            destination,
            dict(tag=plan["tag"], plan=str(args.plan.resolve()), plan_hash=digest(plan), stage="snapshot"),
        )


def observe(plan, now, args, step):
    manifest = plan["lifecycle"]
    dest = report_path(".", manifest)
    with ExitStack() as stack:
        for path in sorted({store(r["path"]) for r in manifest["repositories"].values()}):
            stack.enter_context(locked(path))
        record = load(dest)
        if record.get("retained") and not args.retain:
            ensure(not args.apply, "review retained items before cleanup")
        ensure(
            record["plan_hash"] == digest(plan) and record["plan"] == str(args.plan.resolve()),
            "release scope changed, resume the original plan",
        )
        ensure(manifest["policy"] == registry.policy("."), "lifecycle policy drift")
        ensure(str(roots(".")[1]) == manifest["repositories"]["primary"]["common"], "checkout changed")
        if step in ("merge", "tag"):
            ensure(not args.apply and not args.backfill, "no cleanup before delivery")
            proof = assess_preflight(plan, args.candidate, args.preflight)
            if proof:
                record["preflight"] = dict(proof, step=step)
            record["stage"] = step
            save(dest, record)
            return step, {}
        verify_scope(plan, args.candidate, args.bound_approval, record)
        if step == "verify_deployment":
            ensure(not record.get("receipt"), "resume with original receipt")
            return step, {}
        ensure(step in ("back_merge", "verified"), "unexpected delivery state")
        verify_fleet(manifest, record, args.bound_receipt)
        signature = digest([args.bound_receipt, args.bound_approval])
        ensure(record.get("receipt", signature) == signature, "verified receipt changed")
        for name, last in record.get("repositories", {}).items():
            repo = manifest["repositories"][name]
            root, heads = live(repo)
            for role in ("target", "integration"):
                ensure(
                    contains(root, heads[repo[role]], last[role]), "peer history rewritten since last check"
                )
        record.update(
            receipt=signature,
            candidate=args.candidate,
            tag_object=now["tag"],
            stage="verified",
            receipt_path=str(args.receipt.resolve()),
            approval_path=str(args.approval.resolve()) if args.approval else None,
        )
        # Persist the exact recovery inputs before any write. A failed push or
        # interrupted lock must not leave a misleading terminal success.
        record["stage"] = "closeout_pending"
        save(dest, record)
        report = finish(plan, args.candidate, now["tag"], record, args)
        record.update(report)
        save(dest, record)
        status = report["stage"]
        if not report["repositories"]["primary"]["included"]:
            status = "back_merge"
        return status, report
