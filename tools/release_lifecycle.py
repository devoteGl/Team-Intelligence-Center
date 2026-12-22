#!/usr/bin/env python3
"""Local ownership records for a release. No hooks, no credentials, no implicit writes to Git."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from contextlib import contextmanager

POLICY = "ai-harness/release-lifecycle.json"
TEMP = ("feature/", "fix/", "chore/", "hotfix/", "release/", "test/", "codex/", "refactor/", "docs/", "ci/")
PROTECTED = {"master", "main", "develop", "development", "trunk", "production", "stable"}
FAILURES = (ValueError, OSError, TypeError, KeyError, AttributeError, subprocess.TimeoutExpired)


def ensure(ok, reason):
    if not ok:
        raise ValueError(reason)


def digest(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


class GitFailure(ValueError):
    """A command failed. A write may already have reached Git."""


def git(repo, *args, allow=(0,)):
    env = dict(
        os.environ,
        GIT_TERMINAL_PROMPT="0",
        GIT_NO_REPLACE_OBJECTS="1",
        GIT_GRAFT_FILE=os.devnull,
        GIT_NO_LAZY_FETCH="1",
        GIT_OPTIONAL_LOCKS="0",
    )
    for k in ("GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_NAMESPACE"):
        env.pop(k, None)
    p = subprocess.run(
        ["git", "-C", str(repo), *args],
        env=env,
        stdin=subprocess.DEVNULL,
        capture_output=True,
        timeout=90,
        encoding="utf8",
        errors="surrogateescape",
    )
    if p.returncode not in allow:
        raise GitFailure("git " + args[0] + " failed, verify repository state")
    return p.stdout.rstrip("\n") if p.returncode == 0 else None


def branch(repo, name):
    ensure(
        isinstance(name, str)
        and not name.startswith("-")
        and git(repo, "check-ref-format", "--branch", name) == name,
        "invalid branch",
    )
    return name


def oid(value):
    ensure(
        isinstance(value, str) and re.fullmatch(r"(?:[a-f0-9]{40}|[a-f0-9]{64})", value),
        "full commit required",
    )
    return value


def contains(repo, tip, commit):
    return bool(
        tip
        and commit
        and git(repo, "merge-base", "--is-ancestor", oid(commit), oid(tip), allow=(0, 1)) is not None
    )


def roots(repo):
    base = Path(git(repo, "rev-parse", "--path-format=absolute", "--git-common-dir")).resolve()
    here = Path(git(repo, "rev-parse", "--show-toplevel")).resolve()
    return here, base


def store(repo):
    root = roots(repo)[1] / "tic-lifecycle"
    ensure(not root.is_symlink(), "unsafe registry")
    return root


def load(path):
    ensure(not path.is_symlink() and path.is_file(), "missing or linked " + path.name)
    item = json.loads(path.read_text(encoding="utf-8-sig"))
    ensure(isinstance(item, dict), "object required")
    return item


def save(path, data):
    ensure(not path.is_symlink(), "linked record")
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as stream:
        json.dump(data, stream, sort_keys=True, indent=2)
        stream.flush()
        os.fsync(stream.fileno())
    os.replace(stream.name, path)


@contextmanager
def locked(path):
    path.mkdir(parents=True, mode=0o700, exist_ok=True)
    lock = path / "operation.lock"
    try:
        handle = lock.open("x")
    except FileExistsError:
        raise ValueError("registry busy, reconcile existing operation before retry") from None
    with handle:
        handle.write(str(os.getpid()))
    try:
        yield
    finally:
        lock.unlink()


def trees(repo):
    records = git(repo, "worktree", "list", "--porcelain", "-z").split("\0\0")
    result = []
    for record in filter(None, records):
        row = {}
        for entry in record.strip("\0").split("\0"):
            key, _, value = entry.partition(" ")
            row[key] = value
        result.append(row)
    return result


def identity(path):
    info = path.stat()
    return [info.st_dev, info.st_ino]


def capture(repo, name, task=None, base=None, ready=False, links=()):
    ref = "refs/heads/" + branch(repo, name)
    tip = git(repo, "rev-parse", "--verify", "--quiet", ref, allow=(0, 1))
    matches = [t for t in trees(repo) if t.get("branch") == ref]
    ensure(len(matches) <= 1, "ambiguous branch ownership")
    path = Path(matches[0]["worktree"]).resolve() if matches else None
    if task:
        ensure(tip and base and contains(repo, tip, base), "invalid task baseline")
    return dict(
        id=task,
        branch=name,
        tip=tip,
        base=base,
        ready=ready,
        related=list(links),
        worktree=str(path) if path else None,
        identity=identity(path) if path else None,
    )


def task_path(repo, task):
    ensure(isinstance(task, str) and re.fullmatch("[a-zA-Z0-9][a-zA-Z0-9_.-]{0,95}", task), "invalid task id")
    return store(repo) / ("task-" + task + ".json")


def register(repo, task, name=None, base=None, related=(), ready=False):
    here, common = roots(repo)
    path = task_path(here, task)
    with locked(path.parent):
        previous = load(path) if path.exists() else None
        if previous:
            ensure(previous["id"] == task and not previous.get("closed"), "retired task, use a new id")
            ensure(not name or name == previous["branch"], "task branch changed")
            name = previous["branch"]
        else:
            ensure(not ready, "register before handoff")
            name = name or git(here, "symbolic-ref", "--short", "HEAD")
        branch(here, name)
        base = base or (
            previous["base"] if previous else git(here, "rev-parse", "--verify", "refs/heads/" + name)
        )
        links = list(dict.fromkeys([*(previous or {}).get("related", []), *related]))
        for key in links:
            ensure(key != task and task_path(here, key).exists(), "unknown related task")
        row = capture(here, name, task, base, ready, links)
        if previous:
            ensure(
                all(previous[k] == row[k] for k in ("base", "worktree", "identity")),
                "worktree changed, verify ownership",
            )
        row.update(repo=str(common), updated=int(time.time()))
        save(path, row)
    return row


def policy(repo):
    p = roots(repo)[0] / POLICY
    if not p.exists() and not p.is_symlink():
        return None
    data = load(p)
    ensure(
        data["schema_version"] == 1
        and isinstance(data["repositories"], dict)
        and isinstance(data["pretag_checks"], list)
        and data["pretag_checks"],
        "invalid lifecycle policy",
    )
    return data


def verify_checkout(repo, commit, spec):
    """The release commit cannot opt out by executing in an older checkout."""
    name = POLICY
    paths = git(repo, "ls-tree", "--name-only", oid(commit), "--", name)
    if not paths:
        ensure(not spec, "release policy absent from frozen source")
        return
    ensure(
        paths == name and spec and json.loads(git(repo, "show", commit + ":" + name)) == spec,
        "checkout does not match the committed lifecycle policy",
    )
    runtime = "ai-harness/release-policy.json"
    if git(repo, "ls-tree", "--name-only", commit, "--", runtime):
        ensure(
            load(roots(repo)[0] / runtime) == json.loads(git(repo, "show", commit + ":" + runtime)),
            "checkout does not match the committed runtime policy",
        )


def remote_heads(repo, remote):
    ensure(
        re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", remote) and remote in git(repo, "remote").splitlines(),
        "invalid repository remote",
    )
    url = git(repo, "remote", "get-url", "--all", remote)
    ensure(
        url and "\n" not in url and git(repo, "remote", "get-url", "--push", "--all", remote) == url,
        "ambiguous repository endpoint",
    )
    ensure(
        git(repo, "config", "--bool", "--get", "remote." + remote + ".mirror", allow=(0, 1)) != "true",
        "mirror remote forbidden",
    )
    return digest(url), {
        ref[11:]: oid(v)
        for v, ref in (line.split("\t") for line in git(repo, "ls-remote", "--heads", remote).splitlines())
    }


def resources(repo, source, task_ids, heads, stable, candidate):
    common = str(roots(repo)[1])
    registered = [load(p) for p in store(repo).glob("task-*.json")]
    queue = list(task_ids) + [r["id"] for r in registered if r["branch"] == source and not r.get("closed")]
    # Auto-link explicitly handed-off ancestors that entered this candidate since stable.
    # A name, a similar patch or a historical tag alone is never evidence of ownership.
    if candidate:
        for row in registered:
            if (
                row.get("ready")
                and not row.get("closed")
                and row["tip"]
                and contains(repo, candidate, row["tip"])
                and not contains(repo, stable, row["tip"])
            ):
                queue.append(row["id"])
    items = {}
    seen = set()
    while queue:
        key = queue.pop()
        if key in seen:
            continue
        seen.add(key)
        r = load(task_path(repo, key))
        ensure(r["repo"] == common and r["id"] == key and not r.get("closed"), "invalid task association")
        ensure(r["branch"] not in items, "duplicate task ownership")
        items[r["branch"]] = r
        queue.extend(r["related"])
    if source and source not in items:
        items[source] = capture(repo, source)
    for name, r in items.items():
        r["remote_tip"] = heads.get(name)
        r["owners"] = sorted(t["id"] for t in registered if not t.get("closed") and t["branch"] == name)
    return list(items.values())


def freeze(plan, peers, task_ids, spec):
    source = plan["source"]
    repo, common = roots(".")
    definitions = {
        key: rule
        for key, rule in (spec or {}).get("repositories", {}).items()
        if not rule.get("units") or set(rule["units"]).intersection(plan["units"])
    }
    ensure(
        "primary" not in peers and (not spec or set(peers) == set(definitions)),
        "required peer repositories differ",
    )
    config = dict(
        primary=dict(
            path=str(repo),
            remote=plan["remote"],
            source=source,
            target=plan["target"],
            integration=plan["integration"],
            tasks=task_ids,
        ),
        **peers,
    )
    result = {}
    used = set()
    endpoints = set()
    for key, entry in config.items():
        ensure(re.fullmatch(r"[a-zA-Z0-9_.-]+", key), "invalid peer name")
        path = Path(entry["path"]).resolve()
        root, gitdir = roots(path)
        ensure(root == path and gitdir not in used, "expected a distinct repository root")
        used.add(gitdir)
        rule = definitions.get(key, {})
        remote = entry.get("remote", "origin")
        endpoint, heads = remote_heads(root, remote)
        ensure(endpoint not in endpoints, "duplicate repository endpoint")
        endpoints.add(endpoint)
        target = branch(root, entry.get("target", "master"))
        integration = branch(root, entry.get("integration", "develop"))
        for k, v in [("target", target), ("integration", integration), ("remote", remote)]:
            ensure(k not in rule or rule[k] == v, "unexpected " + key + " " + k)
        commit = None if key == "primary" else oid(entry["commit"])
        if commit:
            ensure(git(root, "cat-file", "-t", commit) == "commit", "peer commit unavailable")
        if key == "primary":
            for k in ("target", "integration", "source"):
                ensure(heads.get(plan[k]) == plan["refs"][k], "refs advanced while registering")
        source_name = entry.get("source")
        if (
            key != "primary"
            and not source_name
            and (source in heads or any(t.get("branch") == "refs/heads/" + source for t in trees(root)))
        ):
            source_name = source
        member_ids = list(entry.get("tasks", []))
        if key != "primary":
            member_ids.extend(task for task in task_ids if task_path(root, task).exists())
        rows = resources(root, source_name, member_ids, heads, heads[target], commit or heads[source])
        for row in rows:
            ensure(row["branch"] not in (target, integration), "long-lived branches cannot be disposable")
        result[key] = dict(
            path=str(Path(trees(root)[0]["worktree"]).resolve()),
            common=str(gitdir),
            target=target,
            integration=integration,
            remote=remote,
            endpoint=endpoint,
            commit=commit,
            baseline={name: heads[name] for name in (target, integration)},
            resources=rows,
        )
    for link in (spec or {}).get("gitlinks", []):
        if link["to"] not in result:
            continue
        parent = result[link["from"]]
        obj = git(parent["path"], "ls-tree", oid(parent["commit"]), "--", link["path"])
        ensure(
            obj == "160000 commit " + result[link["to"]]["commit"] + "\t" + link["path"],
            "gitlink mismatch " + link["path"],
        )
    return dict(
        repositories=result,
        policy=spec,
        tag=plan["tag"],
        environment=plan["environment"],
        scope=plan["scope"],
    )


def report_path(repo, manifest):
    return store(repo) / ("release-" + digest([manifest["environment"], manifest["tag"]]) + ".json")


def pending(repo):
    entries = (load(p) for p in sorted(store(repo).glob("release-*.json")))
    return [row for row in entries if row["stage"] != "completed" or row.get("retained")]


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("action", choices=["register", "ready", "pending", "resume", "close-merge"])
    cli.add_argument("--manifest", type=Path, help="private manifest for already merged tasks")
    cli.add_argument("--id")
    cli.add_argument("--tag")
    cli.add_argument("--environment")
    cli.add_argument("--clearance", type=Path)
    cli.add_argument("--retain", type=Path)
    cli.add_argument("--apply", action="store_true")
    cli.add_argument("--backfill", action="store_true")
    cli.add_argument("--branch")
    cli.add_argument("--base")
    cli.add_argument("--related", action="append", default=[])
    a = cli.parse_args()
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        from release_finish import revisit

        if a.action == "close-merge":
            from merge_closeout import close_merge

            ensure(
                a.manifest
                and not (
                    a.tag
                    or a.environment
                    or a.backfill
                    or a.retain
                    or a.related
                    or a.branch
                    or a.base
                    or a.id
                ),
                "close-merge requires only --manifest and optional --apply --clearance",
            )
            result = close_merge(a.manifest, a.apply, a.clearance)
            print(json.dumps(result, ensure_ascii=False))
            return 0 if result["stage"] == "completed" else 3
        ensure(not a.manifest, "--manifest requires close-merge")
        if a.action == "resume":
            ensure(a.tag and a.environment, "resume requires tag and environment")
            record = load(report_path(".", vars(a)))
            ensure(
                record.get("receipt") and digest(load(Path(record["plan"]))) == record["plan_hash"],
                "resume needs a verified receipt and unchanged plan",
            )
            command = [
                sys.executable,
                "-B",
                str(Path(__file__).resolve().parent / "release-check.py"),
                "check",
                "--plan",
                record["plan"],
                "--candidate",
                record["candidate"],
                "--receipt",
                record["receipt_path"],
            ]
            if record["approval_path"]:
                command.extend(["--approval", record["approval_path"]])
            if a.apply:
                command.append("--apply")
            if a.backfill:
                command.append("--backfill")
            if a.clearance:
                command.extend(["--clearance", str(a.clearance.resolve())])
            if a.retain:
                command.extend(["--retain", str(a.retain.resolve())])
            return subprocess.run(command).returncode
        ensure(not (a.apply or a.backfill or a.clearance or a.retain), "writes require resume")
        result = revisit(".")
        if a.action != "pending":
            result = dict(
                task=register(".", a.id, a.branch, a.base, a.related, a.action == "ready"), backlog=result
            )
        print(json.dumps(result, ensure_ascii=False))
        return 0
    except FAILURES as exc:
        print(json.dumps(dict(error=str(exc) if isinstance(exc, ValueError) else type(exc).__name__)))
        return 2


if __name__ == "__main__":
    sys.exit(main())
