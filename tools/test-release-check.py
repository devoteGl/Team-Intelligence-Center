#!/usr/bin/env python3
"""End-to-end GitFlow checks. All remotes are disposable local repositories."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

CHECK = Path(__file__).with_name("release-check.py").resolve()


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="tic release ")
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name).resolve()
        self.work = self.base / "builder"
        self.peer = self.base / "other"
        self.remote = self.base / "upstream.git"
        self.plan = self.base / "plan.json"
        self.receipt = self.base / "receipt.json"
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1",
                        GIT_ALLOW_PROTOCOL="file", GIT_AUTHOR_NAME="Test", GIT_COMMITTER_NAME="Test",
                        GIT_AUTHOR_EMAIL="test@example.invalid", GIT_COMMITTER_EMAIL="test@example.invalid")
        self.git("init", "--bare", "-q", str(self.remote), cwd=self.base)
        self.git("init", "-q", str(self.work), cwd=self.base)
        self.git("symbolic-ref", "HEAD", "refs/heads/stable")
        self.git("remote", "add", "company", str(self.remote))
        self.first = self.commit("base")
        self.git("branch", "integration")
        self.git("checkout", "-qb", "release/1.0.004")
        self.source = self.commit("feature")
        self.git("push", "-q", "company", "stable", "integration", "HEAD")
        self.git("clone", "-q", "-b", "stable", str(self.remote), str(self.peer), cwd=self.base)
        self.tag = "1.0.004"
        self.args = ["--remote", "company", "--source", "release/1.0.004", "--target", "stable",
                     "--integration", "integration", "--tag", self.tag, "--environment", "prod",
                     "--unit", "api", "--unit", "web"]

    def git(self, *args, cwd=None):
        return subprocess.check_output(["git", *args], cwd=cwd or self.work,
                                       env=self.env, text=True, stderr=subprocess.PIPE).strip()

    def commit(self, name, cwd=None):
        (cwd or self.work).joinpath(name).write_text(name)
        self.git("add", name, cwd=cwd)
        self.git("commit", "-qm", name, cwd=cwd)
        return self.git("rev-parse", "HEAD", cwd=cwd)

    def run_check(self, command, expected, *args):
        p = subprocess.run([sys.executable, str(CHECK), command, "--plan", str(self.plan), *args],
                           cwd=self.work, env=self.env, capture_output=True, text=True, timeout=20)
        self.assertTrue(p.stdout, p.stderr)
        result = json.loads(p.stdout)
        self.assertEqual(result["state"], expected, result)
        self.assertEqual(p.returncode, 0 if expected in ("snapshot", "verified") else
                         2 if expected == "blocked" else 3, result)
        return result

    def start(self, expected="snapshot"):
        return self.run_check("start", expected, *self.args)

    def check(self, expected, candidate=None, receipt=False):
        args = ["--candidate", candidate or self.source]
        if receipt:
            args.extend(["--receipt", str(self.receipt)])
        return self.run_check("check", expected, *args)

    def publish(self):
        self.git("push", "-q", "company", "HEAD:stable")
        self.git("tag", "-a", self.tag, "-m", "release")
        self.git("push", "-q", "company", f"refs/tags/{self.tag}")

    def deploy(self, **changes):
        units = {unit: dict(tag=self.tag, build_sha=self.source, runtime_sha=self.source,
                           artifact="image-" + unit, running_artifact="image-" + unit,
                           run="ci/782", probe="health/782", status="passed") for unit in ("api", "web")}
        units["api"].update(changes)
        self.receipt.write_text(json.dumps(dict(environment="prod", units=units)))

    def advance(self, branch):
        self.git("checkout", "-q", branch, cwd=self.peer)
        updated = self.commit("parallel", self.peer)
        self.git("push", "-q", "origin", "HEAD", cwd=self.peer)
        return updated

    def profile(self):
        path = self.work / 'ai-harness/release-policy.json'
        path.parent.mkdir()
        path.write_text(json.dumps({'schema_version':1,'environments':{'prod': {
            'provider':'server','units':{'api':{'capabilities':['search'],'test_job':'test-api'},
                                         'web':{'capabilities':['page'],'test_job':'test-web'}}}}}))
        return path

    def test_runtime_policy_blocks_stale_config_and_missing_business_proof(self):
        self.profile()
        self.start()
        self.publish()
        self.git('push','-q','company','HEAD:integration')
        self.deploy()
        self.check('blocked',receipt=True)
        approval=self.base/'approved.json'
        tests={name:dict(status='passed',deploy_exit=0, tested_sha=self.first, mapped_sha=self.first,
                         runtime_sha=self.first,probe='smoke/ok',mapping='sync/1',job='test-'+name,run='ci/23')
               for name in ['api','web']}
        auth={'provider':'server','environment':'prod','tag':self.tag,'tag_object':self.git('rev-parse',self.tag),
              'source_commit':self.source,'tool_sha256':'a'*64,'config_revision':'b'*64,
              'previous_revision':'c'*64,'units':tests}
        approval.write_text(json.dumps(auth))
        import hashlib
        receipt=json.loads(self.receipt.read_text())
        receipt.update(provider='server', tool_sha256='a'*64, config_revision='b'*64, previous_revision='c'*64,
                       approval_sha256=hashlib.sha256(json.dumps(auth,sort_keys=True,separators=(',',':')).encode()).hexdigest())
        for name,cap in [('api','search'),('web','page')]:
            receipt['units'][name].update(running_config_revision='b'*64,capabilities={cap:'passed'})
        args=['--candidate',self.source,'--approval',str(approval)]
        self.run_check('check','verify_deployment',*args)
        for key, bad in [('provider','wrong'),('tool_sha256','e'*64),('config_revision','d'*64),
                         ('previous_revision','b'*64),('approval_sha256','a'*64),
                         ('running_config_revision','d'*64),('capabilities',{})]:
            with self.subTest(key=key):
                changed=json.loads(json.dumps(receipt))
                (changed if key in receipt else changed['units']['api'])[key]=bad
                self.receipt.write_text(json.dumps(changed))
                self.run_check('check','blocked',*args,'--receipt',str(self.receipt))
        self.receipt.write_text(json.dumps(receipt))
        self.run_check('check','verified',*args,'--receipt',str(self.receipt))
        tests['api']['deploy_exit']=1
        approval.write_text(json.dumps(auth))
        self.run_check('check','blocked',*args)

    def test_disappearing_project_policy_cannot_downgrade_a_plan(self):
        p=self.profile()
        self.start()
        p.unlink()
        self.check('blocked')

    def test_alternative_is_explicit_and_old_project_cannot_downgrade(self):
        path = self.profile()
        doc = json.loads(path.read_bytes())
        api = doc['environments']['prod']['units']['api']
        api.update(evidence_modes=['isolated'], isolated_checks=['unit'], candidate_checks=['probe'])
        path.write_text(json.dumps(doc))
        self.start('blocked')
        doc['schema_version'] = 2
        for modes in ([], ['skip'], ['isolated','isolated']):
            path.write_text(json.dumps(doc).replace('["isolated"]',json.dumps(modes)))
            self.start('blocked')
        api['isolated_checks'] = []
        path.write_text(json.dumps(doc))
        self.start('blocked')

    def test_isolated_and_legacy_units_require_independent_runtime_proof(self):
        import hashlib
        def hash_value(value):
            return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':')).encode()).hexdigest()
        path = self.profile()
        doc = json.loads(path.read_bytes())
        doc['schema_version'] = 2
        doc['environments']['prod']['units']['api'] = dict(
            capabilities=['search'], evidence_modes=['isolated'], isolated_checks=['unit'],
            candidate_checks=['probe'], require_core_sha=True)
        path.write_text(json.dumps(doc))
        self.start()
        self.publish()
        self.git('push','-q','company','HEAD:integration')
        self.deploy()
        auth = dict(environment='prod',provider='server',tag=self.tag,source_commit=self.source,
                    tag_object=self.git('rev-parse', self.tag), tool_sha256='a'*64,
                    config_revision='b'*64, previous_revision='c'*64)
        result = dict(result='passed',base_revision=self.source,exit_code=0,tests=1,failures=0,
                      skipped=0,errors=0,sha256='f'*64)
        unit = dict(status='passed',evidence_type='isolated',run='build-1',probe='fixture',
                    mapping='sync-1',core_sha=self.first,tested_core_sha=self.first,
                    tested_sha=self.source,mapped_sha=self.first,checks=dict(unit=result))
        unit['report_sha256'] = hash_value([auth,'api',unit])
        web = dict(status='passed',job='test-web',run='ci/1',probe='web',mapping='mapped',
                   tested_sha=self.first,mapped_sha=self.first,runtime_sha=self.first,deploy_exit=0)
        approval = dict(auth,units={'api':unit,'web':web})
        output = self.base/'approval.json'
        args = ['--candidate', self.source, '--approval',str(output)]
        for data in (dict(unit,checks={}),dict(unit,status='failed'),dict(unit,job='fake'),
                     dict(unit,tested_sha=self.first),dict(unit,report_sha256='1'*64),
                     dict(unit,checks=dict(unit=dict(result,skipped=1))),
                     dict(unit,checks=dict(unit=dict(result,exit_code=False))),
                     dict(unit,tested_core_sha=self.source)):
            if data['report_sha256'] == unit['report_sha256']:
                del data['report_sha256']
                data['report_sha256'] = hash_value([auth,'api',data])
            output.write_text(json.dumps(dict(auth,units={'api':data,'web':web})))
            self.run_check('check','blocked',*args)
        output.write_text(json.dumps(approval))
        self.run_check('check','verify_deployment',*args)
        receipt = json.loads(self.receipt.read_text())
        receipt.update(auth,approval_sha256=hash_value(approval))
        for key,cap in [('api','search'),('web','page')]:
            receipt['units'][key].update(running_config_revision=auth['config_revision'],capabilities={cap:'passed'})
        proof = dict(source_commit=self.source,report_sha256=unit['report_sha256'],
                     artifact='image-api',checks={'probe':'passed'})
        for bad in ({},dict(proof,artifact='image-other'),dict(proof,checks={'probe':'failed'}),
                    dict(proof,source_commit=self.first),dict(proof,report_sha256='0'*64)):
            receipt['units']['api']['candidate_verification'] = bad
            self.receipt.write_text(json.dumps(receipt))
            self.run_check('check','blocked',*args,'--receipt',str(self.receipt))
        receipt['units']['api']['candidate_verification'] = proof
        self.receipt.write_text(json.dumps(receipt))
        self.run_check('check','verified',*args,'--receipt',str(self.receipt))

    def test_full_cycle_resume_and_concurrent_back_merge(self):
        self.start()
        self.check("merge")
        self.git("push", "-q", "company", "HEAD:stable")
        self.check("tag")
        self.git("tag", "-a", self.tag, "-m", "release")
        self.check("tag")  # a local tag alone does not prove publication
        self.git("push", "-q", "company", f"refs/tags/{self.tag}")
        self.check("verify_deployment")
        self.deploy()
        self.check("back_merge", receipt=True)
        other = self.advance("integration")
        state = self.check("back_merge", receipt=True)
        self.assertEqual(state["refs"]["integration"], other)
        self.git("merge", "-q", "--no-edit", self.source, cwd=self.peer)
        self.git("push", "-q", "origin", "HEAD", cwd=self.peer)
        self.check("verified", receipt=True)
        self.check("verified", receipt=True)
        self.git("merge-base", "--is-ancestor", other, "company/integration")

    def test_advance_before_start_refreshes_without_switching_or_resetting(self):
        changed = self.advance("stable")
        (self.work / "keep.txt").write_text("local")
        refs = self.start()["refs"]
        self.assertEqual(refs["target"], changed)
        self.assertEqual(self.git("rev-parse", "company/stable"), changed)
        self.assertEqual(self.git("rev-parse", "HEAD"), self.source)
        self.assertEqual((self.work / "keep.txt").read_text(), "local")
        self.check("blocked")
        self.git("checkout", "-q", "--detach", changed)
        self.git("merge", "-q", "--no-edit", self.source)
        self.check("merge", self.git("rev-parse", "HEAD"))

    def test_full_release_cannot_silently_drop_new_develop_commits(self):
        self.advance("integration")
        self.start()
        self.check("blocked")

    def test_hotfix_keeps_unreleased_features_out_of_stable(self):
        feature = self.advance("integration")
        self.args.extend(["--scope", "hotfix"])
        self.start()
        self.check("merge")
        self.publish()
        self.deploy()
        self.check("back_merge", receipt=True)
        self.assertEqual(self.git("rev-parse", "company/stable"), self.source)
        self.assertEqual(self.git("rev-parse", "company/integration"), feature)

    def test_target_moves_during_validation(self):
        self.start()
        self.check("merge")
        self.advance("stable")
        self.check("blocked")

    def test_source_moves_after_merge_before_tag(self):
        self.start()
        self.git("push", "-q", "company", "HEAD:stable")
        self.advance("release/1.0.004")
        self.check("blocked")

    def test_integration_moves_during_testing(self):
        self.start()
        self.advance("integration")
        self.check("blocked")

    def test_deleted_tag_after_deploy_cannot_be_recreated_on_resume(self):
        self.start()
        self.publish()
        self.check("verify_deployment")
        self.git("push", "-q", "company", ":refs/tags/" + self.tag)
        self.check("blocked")

    def test_back_merge_must_keep_latest_seen_integration_tip(self):
        self.start()
        self.publish()
        self.advance("integration")
        self.deploy()
        self.check("back_merge", receipt=True)
        # Simulate a concurrent history rewrite in the disposable bare fixture.
        self.git("update-ref", "refs/heads/integration", self.source, cwd=self.remote)
        self.git("fetch", "-q", "company")  # an IDE refreshes tracking refs between checks
        self.check("blocked", receipt=True)

    def test_remote_release_missing_from_stable_cannot_deploy(self):
        self.start()
        self.git("tag", "-a", self.tag, "-m", "release")
        self.git("push", "-q", "company", f"refs/tags/{self.tag}")
        self.check("blocked")

    def test_unrelated_local_tags_are_preserved_even_with_prune_tags_config(self):
        self.git("config", "fetch.pruneTags", "true")
        self.git("tag", "keep-local")
        self.start()
        self.assertEqual(self.git("rev-parse", "keep-local"), self.source)

    def test_unpushed_source_and_missing_candidate_changes(self):
        self.start()
        self.check("blocked", self.first)
        self.commit("unpublished")
        self.check("blocked")

    def test_remote_unavailable_never_uses_cached_success(self):
        self.start()
        self.publish()
        self.git("push", "-q", "company", "HEAD:integration")
        self.deploy()
        self.check("verified", receipt=True)
        self.remote.rename(self.base / "offline")
        self.check("blocked", receipt=True)

    def test_local_tag_on_wrong_commit_never_replaced(self):
        self.start()
        self.git("tag", "-a", self.tag, self.first, "-m", "other")
        self.check("blocked")
        self.assertEqual(self.git("rev-parse", self.tag + "^{}"), self.first)

    def test_lightweight_or_conflicting_remote_tag_is_not_release(self):
        self.start()
        self.git("push", "-q", "company", "HEAD:stable", "HEAD:refs/tags/" + self.tag)
        self.check("blocked")

    def test_remote_tag_on_wrong_commit_is_not_reused(self):
        self.start()
        self.git("tag", "-a", self.tag, "-m", "unrelated", cwd=self.peer)
        self.git("push", "-q", "origin", "refs/tags/" + self.tag, cwd=self.peer)
        self.check("blocked")

    def test_missing_branch_and_duplicate_snapshot_fail_closed(self):
        self.start()
        saved = self.plan.read_bytes()
        self.start("blocked")
        self.assertEqual(self.plan.read_bytes(), saved)
        self.git("push", "-q", "company", ":integration")
        self.check("blocked")

    def test_no_completion_on_wrong_environment_unit_rollback_or_unverified_build(self):
        self.start()
        self.publish()
        self.git("push", "-q", "company", "HEAD:integration")
        for change in ({"build_sha": self.first}, {"runtime_sha": self.first}, {"tag": "other"},
                       {"running_artifact": "different"}, {"probe": ""}, {"status": "rolled_back"},
                       {"status": "failed"}, {"run": None}):
            with self.subTest(change=change):
                self.deploy(**change)
                self.check("blocked", receipt=True)
        self.deploy()
        data = json.loads(self.receipt.read_text())
        for change in ({"environment": "test"}, {"units": {"api": data["units"]["api"]}}):
            self.receipt.write_text(json.dumps({**data, **change}))
            self.check("blocked", receipt=True)
        self.check("verify_deployment")

    def test_snapshot_cannot_be_reused_for_different_remote(self):
        self.start()
        self.git("remote", "set-url", "company", str(self.base / "another.git"))
        self.check("blocked")


if __name__ == "__main__":
    unittest.main(verbosity=2)
