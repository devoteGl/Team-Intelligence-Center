#!/usr/bin/env python3
"""Exercise real, disposable Git worktrees. No project repositories or external remotes."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

import release_finish as finish
import release_lifecycle as registry


class CheckoutTests(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.temp = Path(scratch.name).resolve()
        clean = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        clean.update(
            GIT_ALLOW_PROTOCOL="file",
            GIT_CONFIG_GLOBAL=os.devnull,
            GIT_CONFIG_NOSYSTEM="1",
            GIT_AUTHOR_NAME="Fixture",
            GIT_COMMITTER_NAME="Fixture",
            GIT_AUTHOR_EMAIL="test@example.invalid",
            GIT_COMMITTER_EMAIL="test@example.invalid",
        )
        env = patch.dict(os.environ, clean, clear=True)
        env.start()
        self.addCleanup(env.stop)
        self.root = self.temp / "owner"
        self.tree = self.temp / "linked task"
        self.remote = self.temp / "server.git"
        self.name = "feature/consumer"
        self.rel = "services/example module"
        self.slot = self.tree / self.rel
        self.create(self.root, self.remote, self.tree, self.name, "example", modules=True)

    def git(self, *args, cwd=None):
        return registry.git(cwd or self.root, *args)

    def create(self, root, remote, tree, name, task, modules=False):
        self.git("init", "-q", "--bare", "-b", "develop", str(remote), cwd=self.temp)
        self.git("init", "-q", "-b", "develop", str(root), cwd=self.temp)
        self.git("remote", "add", "origin", str(remote), cwd=root)
        self.git("commit", "-qm", "baseline", "--allow-empty", cwd=root)
        base = self.git("rev-parse", "HEAD", cwd=root)
        self.git("worktree", "add", "-q", "-b", name, str(tree), cwd=root)
        if modules:
            pins = {}
            for i, rel in enumerate([self.rel, "services/two", "services/three"]):
                self.git("config", "-f", ".gitmodules", f"submodule.dep{i}.path", rel, cwd=tree)
                self.git("config", "-f", ".gitmodules", f"submodule.dep{i}.url", str(root), cwd=tree)
                self.git("update-index", "--add", "--cacheinfo", "160000," + base + "," + rel, cwd=tree)
                (tree / rel).mkdir(parents=True)
                pins[rel] = base
            self.git("add", ".gitmodules", cwd=tree)
            self.pins = pins
        self.git("commit", "-qm", "work", "--allow-empty", cwd=tree)
        source = self.git("rev-parse", "HEAD", cwd=tree)
        self.git("merge", "--no-ff", "-qm", "merge", name, cwd=root)
        self.git("push", "-q", "-u", "origin", "develop", name, cwd=root)
        registry.register(root, task, name, base)
        row = registry.register(root, task, ready=True)
        merge = self.git("rev-parse", "HEAD", cwd=root)
        if modules:
            self.source, self.base, self.merge = source, base, merge
            self.row = dict(row, remote_tip=source)
            self.repo = dict(
                path=str(root),
                common=str(root / ".git"),
                remote="origin",
                endpoint=registry.digest(str(remote)),
                baseline={"develop": base},
                target="develop",
                integration="develop",
                commit=merge,
            )
        return dict(
            path=str(root),
            remote="origin",
            target="develop",
            base=base,
            task=task,
            source=source,
            merged=merge,
            tested_tree=self.git("rev-parse", "HEAD^{tree}", cwd=root),
            evidence="fixture/acceptance",
        )

    def reason(self, commit=None):
        return finish.examine(self.repo, self.row, commit or self.merge)

    def test_empty_slots_are_removed_without_force(self):
        self.assertEqual(self.reason(), "eligible")
        with patch.object(finish, "git", wraps=finish.git) as git:
            self.assertEqual(finish.remove(self.repo, self.row, self.merge, lambda: None), "absent")
        calls = [c.args for c in git.call_args_list if c.args[1:3] == ("worktree", "remove")]
        self.assertEqual(calls, [(self.root, "worktree", "remove", "--", str(self.tree))])
        self.assertFalse(self.tree.exists())
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/" + self.name), "")
        self.assertEqual(self.git("rev-parse", "HEAD:" + self.rel), self.base)

    def test_locally_missing_submodule_is_not_an_empty_slot(self):
        self.slot.rmdir()
        self.assertEqual(self.reason(), "submodule_slot_missing")
        self.assertTrue(self.tree.exists())

    def test_real_initialized_module_remains_owned_even_when_clean_and_ignored(self):
        self.git(
            "-c", "protocol.file.allow=always", "submodule", "update", "--init", "--", self.rel, cwd=self.tree
        )
        self.git("config", "submodule.dep0.ignore", "all", cwd=self.tree)
        self.assertNotEqual(self.reason(), "eligible")
        (self.slot / "private").write_text("preserve")
        self.assertNotEqual(finish.remove(self.repo, self.row, self.merge, lambda: None), "absent")
        self.assertEqual((self.slot / "private").read_text(), "preserve")
        self.assertEqual(self.git("rev-parse", "HEAD", cwd=self.slot), self.base)

    def test_hidden_files_metadata_and_symbolic_links_block_cleanup(self):
        private = self.slot / ".private"
        private.write_text("keep")
        self.assertNotEqual(self.reason(), "eligible")
        private.unlink()
        admin = Path(self.git("rev-parse", "--absolute-git-dir", cwd=self.tree)) / "modules"
        admin.mkdir()
        self.assertNotEqual(self.reason(), "eligible")
        admin.rmdir()
        self.slot.rmdir()
        self.slot.symlink_to(self.temp, target_is_directory=True)
        self.assertNotEqual(self.reason(), "eligible")
        self.assertTrue(self.slot.is_symlink())

    def test_pin_drift_in_index_or_accepted_tree_and_staged_deletion_block(self):
        self.git("update-index", "--cacheinfo", "160000," + self.source + "," + self.rel, cwd=self.tree)
        self.assertNotEqual(self.reason(), "eligible")
        self.git("restore", "--staged", "--", self.rel, cwd=self.tree)
        self.git("update-index", "--cacheinfo", "160000," + self.source + "," + self.rel)
        self.git("commit", "-qm", "move pin")
        self.assertNotEqual(self.reason(self.git("rev-parse", "HEAD")), "eligible")
        self.git("rm", "--cached", "--", self.rel, cwd=self.tree)
        self.assertNotEqual(self.reason(), "eligible")

    def test_late_file_does_not_disappear(self):
        def change():
            (self.slot / "late").write_text("changed after review")

        self.assertNotEqual(finish.remove(self.repo, self.row, self.merge, change), "absent")
        self.assertEqual((self.slot / "late").read_text(), "changed after review")

    def test_parent_and_other_checkout_initialized_do_not_contaminate_empty_worktree(self):
        self.git("-c", "protocol.file.allow=always", "submodule", "update", "--init", "--", self.rel)
        nested = self.root / self.rel
        (nested / "editing").write_text("work in progress")
        self.assertEqual(finish.remove(self.repo, self.row, self.merge, lambda: None), "absent")
        self.assertEqual((nested / "editing").read_text(), "work in progress")

    def test_lost_reply_after_each_write_is_reconciled_without_replay(self):
        real = finish.git
        calls = []

        def timeout(repo, *args, **kw):
            result = real(repo, *args, **kw)
            if args[0] in ("push", "update-ref") or args[:2] == ("worktree", "remove"):
                calls.append(args[0])
                raise subprocess.TimeoutExpired(args, 1)
            return result

        self.git("push", "-q", "origin", self.base + ":refs/heads/integration")
        self.repo["integration"] = "integration"
        self.repo["baseline"]["integration"] = self.base
        with patch.object(finish, "git", side_effect=timeout):
            self.assertTrue(finish.reconcile(self.repo, self.merge, True)["included"])
            self.assertEqual(finish.remove(self.repo, self.row, self.merge, lambda: None), "absent")
        self.assertEqual(calls, ["push", "worktree", "push", "update-ref"])

    def test_rejected_remote_write_preserves_local_ref_and_retries_only_on_resume(self):
        real = finish.git
        calls = []

        def refusal(repo, *args, **kw):
            if args[0] == "push":
                calls.append(args)
                raise registry.GitFailure("rejected")
            return real(repo, *args, **kw)

        with patch.object(finish, "git", side_effect=refusal):
            reason = finish.remove(self.repo, self.row, self.merge, lambda: None)
        self.assertEqual(reason, "remote_removal_unconfirmed")
        self.assertEqual(len(calls), 1)
        self.assertEqual(self.git("rev-parse", self.name), self.source)
        self.assertFalse(self.tree.exists())
        self.assertEqual(finish.remove(self.repo, self.row, self.merge, lambda: None), "absent")

    def test_identity_and_gitlink_mapping_are_independently_enforced(self):
        (self.tree / ".gitmodules").write_text("invalid")
        self.assertNotEqual(self.reason(), "eligible")
        self.git("restore", "--", ".gitmodules", cwd=self.tree)
        self.git("config", "-f", ".gitmodules", "submodule.dep0.path", "other")
        self.git("commit", "-qam", "different module mapping")
        self.assertEqual(self.reason(self.git("rev-parse", "HEAD")), "submodule_mapping_mismatch")
        self.assertEqual(
            finish.examine(self.repo, dict(self.row, identity=[0, 0]), self.merge), "path_reused"
        )

    def manifest(self, peer=False):
        entries = {
            "primary": dict(
                path=str(self.root),
                remote="origin",
                target="develop",
                base=self.base,
                task="example",
                source=self.source,
                merged=self.merge,
                tested_tree=self.git("rev-parse", "HEAD^{tree}"),
            )
        }
        if peer:
            entries["service"] = self.create(
                self.temp / "service",
                self.temp / "svc.git",
                self.temp / "peer tree",
                "feature/peer",
                "second",
            )
        for name, entry in entries.items():
            path = self.temp / (name + ".receipt")
            entry.update(evidence=str(path), required=["unit", "integration"])
            path.write_text(
                json.dumps(
                    dict(
                        result="passed",
                        tested_tree=entry["tested_tree"],
                        checks=dict(unit="passed", integration="passed"),
                    )
                )
            )
        file = self.temp / "manifest.json"
        file.write_text(json.dumps(dict(id="demo", repositories=entries)))
        return file

    def cli(self, *args, code=0):
        result = subprocess.run(
            [sys.executable, "-B", Path(registry.__file__), *args],
            cwd=self.root,
            text=True,
            capture_output=True,
            timeout=75,
        )
        self.assertEqual(result.returncode, code, result.stdout + result.stderr)
        return json.loads(result.stdout)

    def clear(self, result, **changes):
        grant = dict(
            scope=result["scope"],
            observed_at=int(time.time()),
            cleanup=True,
            evidence="verified fixture",
            sessions_clear=True,
            prs_clear=True,
            pipelines_clear=True,
            consumers_clear=True,
        )
        grant.update(changes)
        file = self.temp / "permission.json"
        file.write_text(json.dumps(grant))
        return ["--apply", "--clearance", file]

    def test_plain_pr_closeout_needs_no_tag_and_cannot_delete_recreated_branch(self):
        args = ["close-merge", "--manifest", self.manifest()]
        before = self.cli(*args, code=3)
        self.assertEqual(before["resources"][0]["reason"], "eligible")
        self.assertTrue(self.tree.exists())
        self.cli(*args, *self.clear(before, prs_clear=False), code=2)
        self.assertEqual(self.cli("pending")[0]["next"], "close-merge")
        grant = self.clear(before)
        result = self.cli(*args, *grant)
        self.assertEqual(result["stage"], "completed")
        self.assertEqual(self.cli("pending"), [])
        self.assertEqual(self.git("tag", "-l"), "")
        self.assertFalse(self.tree.exists())
        self.assertEqual(self.cli(*args)["stage"], "completed")
        self.git("branch", self.name, self.source)
        self.cli(*args, *grant, code=2)
        self.assertEqual(self.git("rev-parse", self.name), self.source)

    def test_missing_or_changed_peer_evidence_blocks_both_before_removal(self):
        args = ["close-merge", "--manifest", self.manifest(peer=True)]
        before = self.cli(*args, code=3)
        proof = self.temp / "service.receipt"
        original = proof.read_text()
        proof.write_text("{}")
        self.cli(*args, *self.clear(before), code=2)
        self.assertEqual(self.cli("pending")[0]["next"], "reconcile_evidence")
        self.assertTrue(self.tree.exists() and (self.temp / "peer tree").exists())
        proof.write_text(original)
        (self.temp / "peer tree" / "something").write_text("in use")
        delayed = self.cli(*args, *self.clear(before), code=3)
        self.assertTrue((self.temp / "peer tree" / "something").is_file())
        self.assertFalse(self.tree.exists())
        self.assertIn("dirty_or_ignored", str(delayed))
        (self.temp / "peer tree" / "something").unlink()
        self.assertEqual(self.cli(*args, *self.clear(before))["stage"], "completed")

    def test_post_merge_revert_invalidates_clearance_even_with_matching_history(self):
        args = ["close-merge", "--manifest", self.manifest()]
        before = self.cli(*args, code=3)
        self.git("revert", "-m", "1", "--no-edit", self.merge)
        self.git("push", "-q", "origin", "develop")
        self.cli(*args, *self.clear(before), code=2)
        self.assertTrue(self.tree.exists())

    def test_evidence_in_disposable_checkout_is_rejected_and_preserved(self):
        path = self.manifest()
        proof = json.loads(path.read_text())
        link = self.tree / "receipt"
        link.write_text((self.temp / "primary.receipt").read_text())
        proof["repositories"]["primary"]["evidence"] = str(link)
        path.write_text(json.dumps(proof))
        self.cli("close-merge", "--manifest", path, code=2)
        self.assertTrue(link.exists())

    def test_peer_tip_repair_downloads_missing_objects_without_moving_refs(self):
        peer = self.temp / "concurrent"
        self.git("clone", "-q", str(self.remote), str(peer))
        self.git("commit", "-qm", "parallel", "--allow-empty", cwd=peer)
        latest = self.git("rev-parse", "HEAD", cwd=peer)
        self.git("push", "-q", "origin", "develop", cwd=peer)
        self.assertIsNone(registry.git(self.root, "cat-file", "-e", latest, allow=(0, 1, 128)))
        prior = self.git("rev-parse", "origin/develop")
        result = finish.reconcile(self.repo, self.merge)
        self.assertTrue(result["included"])
        self.assertEqual(result["target"], latest)
        self.assertEqual(self.git("rev-parse", "origin/develop"), prior)
        self.assertEqual(self.git("rev-parse", "HEAD"), self.merge)

    def test_cannot_skip_a_pending_tagged_release_via_merge_only_path(self):
        path = self.manifest()
        frozen = self.temp / "prior-plan.json"
        plan = dict(lifecycle=dict(repositories={"primary": dict(self.repo, resources=[self.row])}))
        frozen.write_text(json.dumps(plan))
        registry.save(
            registry.store(self.root) / "release-test.json",
            dict(plan=str(frozen), plan_hash=registry.digest(plan), stage="closeout_pending"),
        )
        item = self.cli("close-merge", "--manifest", path, code=2)
        self.assertIn("pending release", item["error"])
        self.assertTrue(self.tree.exists())

    def test_other_active_task_can_hold_a_handed_off_dependency(self):
        self.git("branch", "feature/still-working", self.source)
        registry.register(self.root, "consumer", "feature/still-working", self.source, ["example"])
        self.assertEqual(self.reason(), "active_dependency")
        self.assertEqual(finish.remove(self.repo, self.row, self.merge, lambda: None), "active_dependency")
        self.assertTrue(self.tree.is_dir())
        registry.register(self.root, "consumer", ready=True)
        self.assertEqual(self.reason(), "eligible")

    def test_failed_native_check_or_missing_required_item_never_freezes_success(self):
        path = self.manifest()
        receipt = self.temp / "primary.receipt"
        data = json.loads(receipt.read_bytes())
        for checks in ({"unit": "passed"}, {"unit": "passed", "integration": "failed"}):
            receipt.write_text(json.dumps(dict(data, checks=checks)))
            self.cli("close-merge", "--manifest", path, code=2)
            self.assertTrue(self.tree.exists())
            self.assertEqual(self.git("rev-parse", self.name), self.source)


if __name__ == "__main__":
    unittest.main(verbosity=2)
