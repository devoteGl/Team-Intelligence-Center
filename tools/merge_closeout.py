"""Reconcile already merged tasks. This path never merges, publishes or invents a deployment receipt."""

from contextlib import ExitStack
from pathlib import Path
import re

import release_finish as finish
import release_lifecycle as ledger
from release_lifecycle import branch, contains, digest, ensure, git, load, oid, roots, save, store


def inspect_evidence(entry):
    evidence = Path(entry["evidence"])
    ensure(evidence.is_absolute(), "absolute evidence path required")
    receipt = load(evidence)
    required = entry["required"]
    ensure(
        isinstance(required, list) and required and all(isinstance(k, str) and k.strip() for k in required),
        "declare native acceptance checks",
    )
    checks = receipt["checks"]
    ensure(
        receipt["result"] == "passed"
        and receipt["tested_tree"] == entry["tested_tree"]
        and isinstance(checks, dict)
        and set(required) <= set(checks)
        and all(value == "passed" for value in checks.values()),
        "incomplete merge acceptance",
    )
    return digest(receipt)


def freeze(entry):
    root = Path(entry["path"])
    ensure(
        root.is_absolute()
        and root == roots(root)[0]
        and root == Path(ledger.trees(root)[0]["worktree"]).resolve(),
        "run from a persistent repository root",
    )
    task = load(ledger.task_path(root, entry["task"]))
    source = oid(entry["source"])
    target = branch(root, entry["target"])
    remote = entry["remote"]
    endpoint, heads = ledger.remote_heads(root, remote)
    ensure(task["tip"] == source and task["branch"] != target, "wrong registered source")
    ensure(target in heads and heads.get(task["branch"], source) == source, "remote source advanced")
    # Limit the manifest to the explicitly registered task and its declared helpers.
    rows = ledger.resources(root, task["branch"], [entry["task"]], heads, entry["base"], None)
    ensure(all(r["branch"] != target for r in rows), "protected merge target")
    ensure(
        all(not r["branch"].startswith(("release/", "hotfix/")) for r in rows),
        "release and hotfix branches require release closeout",
    )
    return dict(
        path=str(root),
        common=str(roots(root)[1]),
        target=target,
        integration=target,
        baseline={target: oid(entry["base"])},
        commit=oid(entry["merged"]),
        remote=remote,
        endpoint=endpoint,
        resources=rows,
        evidence=inspect_evidence(entry),
    )


def verify(entry, repo):
    ensure(inspect_evidence(entry) == repo["evidence"], "native evidence changed")
    for pending in ledger.pending(repo["path"]):
        plan = load(Path(pending["plan"]))
        ensure(digest(plan) == pending["plan_hash"], "unresolved release plan")
        protected = {
            r["branch"]
            for record in plan["lifecycle"]["repositories"].values()
            if record["common"] == repo["common"]
            for r in record["resources"]
        }
        ensure(
            not protected.intersection(r["branch"] for r in repo["resources"]),
            "task belongs to a pending release",
        )
    root, heads = finish.live(repo)
    landed = repo["commit"]
    target = heads[repo["target"]]
    ensure(
        contains(root, target, landed)
        and contains(root, landed, entry["base"])
        and contains(root, landed, entry["source"]),
        "merge ancestry not verified",
    )
    ensure(git(root, "rev-parse", landed + "^{tree}") == oid(entry["tested_tree"]), "untested merge tree")
    if target != landed:
        # Unrelated work can advance the target. A revert of any delivered file
        # reopens acceptance even when the original merge is still an ancestor.
        def changed(start, end):
            return set(
                filter(
                    None,
                    git(
                        root, "diff", "--no-ext-diff", "--no-renames", "--name-only", "-z", start, end, "--"
                    ).split("\0"),
                )
            )

        ensure(
            not changed(entry["base"], landed).intersection(changed(landed, target)),
            "delivered files changed on the merge target",
        )
    return dict(target=target, commit=landed, included=True)


def close_merge(path, apply=False, clearance=None):
    manifest = load(path)
    group = manifest["id"]
    entries = manifest["repositories"]
    ensure(
        isinstance(group, str)
        and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,95}", group)
        and isinstance(entries, dict)
        and entries,
        "merge id and repositories required",
    )
    home = store(".")
    folders = {store(item["path"]) for item in entries.values()}
    ensure(home in folders and len(folders) == len(entries), "distinct registered repositories required")
    ensure(
        "primary" in entries and store(entries["primary"]["path"]) == home, "run in the primary repository"
    )
    dest = home / ("merge-" + digest(group) + ".json")
    with ExitStack() as stack:
        for folder in sorted(folders):
            stack.enter_context(ledger.locked(folder))
        if dest.exists():
            record = load(dest)
            ensure(
                record["manifest"] == str(path.resolve()) and record["manifest_hash"] == digest(manifest),
                "resume with the original merge manifest",
            )
            repos = record["frozen"]
            ensure(digest([manifest, repos]) == record["scope"], "merge scope changed")
        else:
            ensure(not apply, "inspect the merge scope before requesting cleanup")
            repos = {name: freeze(item) for name, item in entries.items()}
            ensure(
                len({r["endpoint"] for r in repos.values()}) == len(repos), "duplicate repository endpoints"
            )
            record = dict(
                id=group,
                stage="closeout_pending",
                manifest=str(path.resolve()),
                manifest_hash=digest(manifest),
                frozen=repos,
                scope=digest([manifest, repos]),
            )
        for repo in repos.values():
            for item in repo["resources"]:
                if item["worktree"]:
                    ensure(
                        not any(
                            p.resolve().is_relative_to(Path(item["worktree"]))
                            for p in [
                                path,
                                *(Path(v["evidence"]) for v in entries.values()),
                                *([clearance] if clearance else []),
                            ]
                        ),
                        "archive evidence outside temporary checkouts",
                    )

        def confirm():
            ensure(digest(load(path)) == record["manifest_hash"], "manifest changed during closeout")
            return {name: verify(entries[name], repo) for name, repo in repos.items()}

        def authorize():
            finish.check_clearance(clearance, record["scope"], "cleanup")
            confirm()

        result = dict(stage="closeout_pending", scope=record["scope"], repositories=confirm(), resources=[])
        if apply:
            authorize()
        if record["stage"] == "completed":
            # A recreated branch, even at the same SHA, is not owned by this operation.
            ensure(
                all(
                    finish.examine(repo, row, repo["commit"]) == "absent"
                    for repo in repos.values()
                    for row in repo["resources"]
                ),
                "retired merge resources reappeared",
            )
            return {key: record[key] for key in result}
        save(dest, record)
        report = finish.settle_resources(repos, None, result, {}, apply, authorize, confirm)
        save(dest, dict(record, **report))
        return report


def pending_merges(repo):
    items = []
    for path in sorted(store(repo).glob("merge-*.json")):
        record = load(path)
        if record["stage"] == "completed":
            continue
        view = dict(id=record["id"], stage=record["stage"], manifest=record["manifest"], next="close-merge")
        try:
            data = load(Path(record["manifest"]))
            ensure(digest(data) == record["manifest_hash"], "changed merge manifest")
            view["remaining"] = []
            for name, item in record["frozen"].items():
                verify(data["repositories"][name], item)
                for row in item["resources"]:
                    reason = finish.examine(item, row, item["commit"])
                    if reason != "absent":
                        view["remaining"].append([name, row["branch"], reason])
        except ledger.FAILURES:
            view["next"] = "reconcile_evidence"
        items.append(view)
    return items
