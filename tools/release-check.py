#!/usr/bin/env python3
"""Check a tagged GitFlow release against live refs and project deployment receipts.

Never merge, push, create a tag, run deployment commands or switch the worktree.
Exit 0 for a new snapshot or verified check, 3 for the next step, 2 if blocked.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

SCOPES = ("full", "hotfix", "selected")


class Blocked(Exception):
    pass


def require(condition, reason):
    if not condition:
        raise Blocked(reason)


def git(*args, optional=False):
    # Never print command output on failure: transport errors can contain credentials.
    proc = subprocess.run(["git", *args], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                          text=True, timeout=120, env=dict(os.environ, GIT_TERMINAL_PROMPT="0",
                                                         GIT_NO_REPLACE_OBJECTS="1"))
    if optional and proc.returncode == 1:
        return None
    require(proc.returncode == 0, f"git {args[0]} failed ({proc.returncode})")
    return proc.stdout.strip()


def contains(tip, commit):
    return git("merge-base", "--is-ancestor", commit, tip, optional=True) is not None


def valid_sha(value):
    return isinstance(value, str) and re.fullmatch(r"(?:[0-9a-f]{40}|[0-9a-f]{64})", value)


def read_json(path):
    data = json.loads(path.read_text(encoding="utf-8-sig"))
    require(isinstance(data, dict), "expected a JSON object")
    return data


def save_once(path, data):
    with path.open("x", encoding="utf-8") as out:
        json.dump(data, out, ensure_ascii=False, indent=2)
        out.write("\n")


def validate_plan(plan):
    remote = plan["remote"]
    require(plan["scope"] in SCOPES, "unknown release scope")
    require(git("rev-parse", "--is-inside-work-tree") == "true", "run in the target checkout")
    require(re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_.-]*", remote) and
            remote in git("remote").splitlines(), "expected one configured remote name")
    fetch_url = git("remote", "get-url", "--all", remote)
    push_url = git("remote", "get-url", "--push", "--all", remote)
    require(fetch_url and "\n" not in fetch_url and fetch_url == push_url,
            "verify multiple or different fetch/push endpoints separately")
    fingerprint = hashlib.sha256(fetch_url.encode()).hexdigest()
    require(plan.get("endpoint", fingerprint) == fingerprint, "remote endpoint changed")
    plan["endpoint"] = fingerprint
    branches = [plan[key] for key in ("source", "target", "integration")]
    require(len(set(branches)) == 3, "expected distinct GitFlow branches")
    for branch in branches:
        require(git("check-ref-format", "--branch", branch) == branch, "expected literal branch name")
    git("check-ref-format", "refs/tags/" + plan["tag"])
    units = plan["units"]
    require(isinstance(units, list) and units and len(set(units)) == len(units) and
            all(isinstance(x, str) and x.strip() for x in [plan["environment"], *units]),
            "expected one environment and unique deployment units")


def refresh(plan):
    """Update tracking refs only, then compare against an independent advertisement."""
    remote = plan["remote"]
    names = {k: plan[k] for k in ("source", "target", "integration")}
    tag = "refs/tags/" + plan["tag"]
    # Explicit refspec avoids writing to heads via custom/mirror fetch mappings.
    git("fetch", "--atomic", "--prune", "--tags", "--no-prune-tags", "--refmap=",
        "--no-write-fetch-head", "--no-recurse-submodules", remote,
        "refs/heads/*:refs/remotes/" + remote + "/*")
    heads = ["refs/heads/" + name for name in names.values()]
    advertised = git("ls-remote", remote, *heads, tag, tag + "^{}")
    refs = {name: sha for sha, name in (line.split("\t") for line in advertised.splitlines())}
    current = {}
    for key, name in names.items():
        sha = refs.get("refs/heads/" + name)
        tracking = git("rev-parse", "--verify", "--quiet", f"refs/remotes/{remote}/{name}", optional=True)
        require(sha == tracking, f"{key} changed during refresh; fetch again")
        require(sha or key == "source", f"missing remote {key}")
        current[key] = sha
    current["tag"] = refs.get(tag)
    current["tag_commit"] = refs.get(tag + "^{}")
    if current["tag"]:
        require(current["tag_commit"], "remote tag must be annotated")
        require(git("rev-parse", "--verify", tag) == current["tag"], "local and remote tag objects differ")
    return current


def runtime_policy(plan):
    """Only projects declaring a runtime policy acquire the extra gates."""
    path = Path(git("rev-parse", "--show-toplevel")) / "ai-harness/release-policy.json"
    if not path.exists() and not path.is_symlink():
        return None
    document = read_json(path)
    require(document.get("schema_version") == 1, "unsupported release policy")
    policy = document["environments"].get(plan["environment"])
    require(isinstance(policy, dict) and policy.get("provider"), "undeclared delivery environment")
    require(policy.get("tagged_release", True) is True, "use the project test runner for this environment")
    for name in plan["units"]:
        unit = policy["units"].get(name)
        require(isinstance(unit, dict) and isinstance(unit.get("test_job"), str) and unit["test_job"].strip(),
                f"{name}: declare the test job")
        caps = unit.get("capabilities")
        require(isinstance(caps, list) and caps and all(isinstance(c, str) and c.strip() for c in caps),
                f"{name}: declare required capabilities")
    return policy


def check_approval(plan, candidate, tag_object, approval):
    profile = plan["runtime_policy"]
    require(approval.get("environment") == plan["environment"] and
            approval.get("provider") == profile["provider"], "unexpected release route")
    require(approval.get("tag") == plan["tag"] and approval.get("source_commit") == candidate and
            approval.get("tag_object") == tag_object, "wrong approved tag or commit")
    for key in ("tool_sha256", "config_revision", "previous_revision"):
        require(isinstance(approval.get(key), str) and re.fullmatch("[a-f0-9]{64}", approval[key]),
                f"missing approved {key}")
    require(set(approval["units"]) == set(plan["units"]), "approved unit mismatch")
    for name in plan["units"]:
        test = approval["units"][name]
        rule = profile["units"][name]
        require(test.get("job") == rule["test_job"] and test.get("status") == "passed" and
                type(test.get("deploy_exit")) is int and test["deploy_exit"] == 0,
                f"{name}: test deployment not verified")
        require(valid_sha(test.get("mapped_sha")) and
                test["mapped_sha"] == test.get("tested_sha") == test.get("runtime_sha"),
                f"{name}: test/production mapping mismatch")
        if rule.get("require_core_sha"):
            require(valid_sha(test.get("core_sha")) and test["core_sha"] == test.get("tested_core_sha"),
                    f"{name}: shared dependency mismatch")
        for key in ("run", "mapping", "probe"):
            require(isinstance(test.get(key), str) and test[key].strip(), f"{name}: missing test {key}")


def check_runtime(plan, approval, receipt):
    digest = hashlib.sha256(json.dumps(approval, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    require(receipt.get("approval_sha256") == digest, "deployment used different approval")
    for key in ("provider", "tool_sha256", "config_revision", "previous_revision"):
        require(approval[key] == receipt.get(key), f"runtime evidence mismatch: {key}")
    for name, unit in receipt["units"].items():
        require(unit.get("running_config_revision") == approval["config_revision"],
                f"{name}: runtime configuration differs")
        capabilities = unit.get("capabilities", {})
        for cap in plan["runtime_policy"]["units"][name]["capabilities"]:
            require(capabilities.get(cap) == "passed", f"{name}: required capability not verified: {cap}")


def check_deployment(plan, candidate, receipt):
    require(receipt["environment"] == plan["environment"], "wrong deployment environment")
    units = receipt["units"]
    require(isinstance(units, dict) and set(units) == set(plan["units"]), "deployment unit mismatch")
    for name, unit in units.items():
        require(isinstance(unit, dict) and unit.get("status") == "passed", f"{name}: deployment not healthy")
        require(unit.get("tag") == plan["tag"] and unit.get("build_sha") == candidate and
                unit.get("runtime_sha") == candidate, f"{name}: tag/build/runtime mismatch")
        for key in ("artifact", "run", "probe"):
            value = unit.get(key)
            require(isinstance(value, str) and value.strip(), f"{name}: missing {key} evidence")
        require(unit["running_artifact"] == unit["artifact"], f"{name}: wrong running artifact")


def remember_published(plan_path, now, candidate):
    """Keep the last observed remote tips even if another client refreshes Git's cache."""
    journal = plan_path.with_name(plan_path.name + ".tag")
    current = {"tag": now["tag"], "candidate": candidate,
               "integration": now["integration"], "target": now["target"]}
    require(not journal.is_symlink(), "invalid release journal")
    if journal.exists():
        previous = json.loads(journal.read_text(encoding="utf-8").splitlines()[-1])
        require(previous["tag"] == now["tag"] and previous["candidate"] == candidate,
                "published tag disappeared or changed")
        if previous == current:
            return
        for key in ("integration", "target"):
            require(valid_sha(previous[key]) and contains(now[key], previous[key]),
                    f"{key} lost previously observed commits")
    if now["tag"]:
        with journal.open("a", encoding="utf-8") as out:
            out.write(json.dumps(current) + "\n")


def next_step(plan, now, args):
    base = plan["refs"]
    candidate = args.candidate
    require(valid_sha(candidate) and git("cat-file", "-t", candidate) == "commit",
            "expected the full tested commit SHA")
    for key in ("source", "target", "integration"):
        require(valid_sha(base[key]), "invalid baseline")
    require(contains(candidate, base["source"]), "candidate omits release source")
    require(contains(candidate, base["target"]), "candidate omits stable baseline")
    if plan["scope"] == "full":
        require(contains(candidate, base["integration"]), "candidate omits integration baseline")
    require(contains(now["integration"], base["integration"]), "integration history rewritten")

    tag_ref = "refs/tags/" + plan["tag"]
    local_tag = git("rev-parse", "--verify", "--quiet", tag_ref, optional=True)
    if local_tag:
        require(git("cat-file", "-t", local_tag) == "tag" and
                git("rev-parse", tag_ref + "^{commit}") == candidate, "conflicting local tag")
    if now["tag"]:
        require(now["tag_commit"] == candidate, "wrong remote tag target")
        require(contains(now["target"], candidate), "release missing from stable branch")
    remember_published(args.plan, now, candidate)
    if not now["tag"]:
        require(not args.receipt, "deployment receipt without remote tag")
        require(now["source"] == base["source"], "source changed; reassess scope")
        local = git("rev-parse", "--verify", "--quiet", "refs/heads/" + plan["source"], optional=True)
        require(not local or contains(now["source"], local), "local source has unpublished commits")
        require(now["integration"] == base["integration"], "integration advanced; reassess scope")
        if now["target"] != candidate:
            require(now["target"] == base["target"], "target changed; rebuild and retest")
            return "merge"
        return "tag"

    approval = None
    if plan.get("runtime_policy"):
        require(args.approval, "runtime policy requires --approval before deployment")
        approval = read_json(args.approval)
        check_approval(plan, candidate, now["tag"], approval)
    if not args.receipt:
        require(now["target"] == candidate, "stable advanced; check active deployment before proceeding")
        return "verify_deployment"
    receipt = read_json(args.receipt)
    check_deployment(plan, candidate, receipt)
    if approval:
        check_runtime(plan, approval, receipt)
    return "verified" if contains(now["integration"], candidate) else "back_merge"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    start = commands.add_parser("start", help="freeze remote baseline before preparing a candidate")
    check = commands.add_parser("check", help="refresh and identify the next unverified step")
    for cmd in (start, check):
        cmd.add_argument("--plan", type=Path, required=True)
    for key in ("remote", "source", "target", "integration", "tag", "environment"):
        start.add_argument("--" + key, required=True)
    start.add_argument("--unit", action="append", required=True)
    start.add_argument("--scope", choices=SCOPES, default="full",
                       help="full includes the frozen integration tip; hotfix/selected use a scoped source")
    check.add_argument("--candidate", required=True)
    check.add_argument("--receipt", type=Path)
    check.add_argument("--approval", type=Path, help="reviewed per-environment test and runtime manifest")
    args = parser.parse_args()
    result = {}
    try:
        if args.command == "start":
            require(not args.plan.exists(), "snapshot exists; resume it or use a new path")
            plan = {k: getattr(args, k) for k in ("remote", "source", "target", "integration",
                                                  "tag", "environment", "scope")}
            plan["units"] = args.unit
        else:
            plan = read_json(args.plan)
            require(plan["endpoint"] and plan["refs"]["tag"] is None, "invalid release snapshot")
        validate_plan(plan)
        profile = runtime_policy(plan)
        if args.command == "start":
            if profile:
                plan["runtime_policy"] = profile
        else:
            require(plan.get("runtime_policy") == profile, "project runtime policy changed or missing")
            require(not args.approval or profile, "approval provided without a project runtime policy")
        refs = refresh(plan)
        result["refs"] = refs
        if args.command == "start":
            require(refs["source"], "publish the authorized source branch before freezing scope")
            require(not refs["tag"], "remote tag already published; resume the original release")
            plan["refs"] = refs
            save_once(args.plan, plan)
            state = "snapshot"
        else:
            state = next_step(plan, refs, args)
            result["candidate"] = args.candidate
        print(json.dumps(dict(result, state=state)))
        return 0 if state in ("snapshot", "verified") else 3
    except (Blocked, OSError, ValueError, KeyError, TypeError, IndexError, AttributeError, subprocess.TimeoutExpired) as exc:
        reason = str(exc) if isinstance(exc, Blocked) else type(exc).__name__
        print(json.dumps(dict(result, state="blocked", reason=reason)))
        return 2


if __name__ == "__main__":
    sys.exit(main())
