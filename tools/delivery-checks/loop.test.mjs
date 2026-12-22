import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { digest, fileDigest } from './gate.mjs';
import { runDelivery, runPlan } from './loop.mjs';

async function fixture(t) {
  const root = await mkdtemp(join(tmpdir(), 'tic-loop-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const expected = join(root, 'expected'), input = join(root, 'output');
  await writeFile(expected, 'all rows');
  await writeFile(input, 'first row');
  const contract = {
    version: 1, id: 'export', outcome: 'Export all rows', inputs: ['output'],
    protected_inputs: { expected: await fileDigest(expected) },
    checks: [{ id: 'compare', kind: 'test', evidence_level: 'fixture', covers: ['AC-1'] }],
    decisions: [], repair_policy: { max_attempts: 4, no_progress_limit: 2 },
  };
  const records = [];
  async function verify({ attempt, inputs, contract_sha256 }) {
    const matches = (await readFile(input, 'utf8')) === (await readFile(expected, 'utf8'));
    const path = 'actual-' + attempt;
    await writeFile(join(root, path), String(matches));
    return { version: 1, contract_sha256, inputs, checks: [{
      id: 'compare', source: 'program', covers: ['AC-1'], evidence_level: 'fixture',
      result: matches ? 'passed' : 'failed', details: 'file comparison',
      artifacts: [{ path, sha256: await fileDigest(join(root, path)) }],
    }] };
  }
  return { root, input, expected, contract, verify, records, record: entry => records.push(entry) };
}

test('automatic repair rechecks real files and retains both attempts', async t => {
  const f = await fixture(t);
  const result = await runDelivery({ ...f, actions: { repair: () => writeFile(f.input, 'all rows') } });
  assert.deepEqual(f.records.map(r => r.next_action), ['repair', 'deliver']);
  assert.equal(result.result, 'passed');
  assert.equal(result.execution_authorized, false);
  assert.notEqual(f.records[0].inputs.output, f.records[1].inputs.output);
  assert.equal(await readFile(join(f.root, 'actual-1'), 'utf8'), 'false');
});

test('a changed implementation during verification requires another run', async t => {
  const f = await fixture(t);
  await writeFile(f.input, 'all rows');
  let once = true;
  const verify = async args => {
    const report = await f.verify(args);
    if (once) { once = false; await writeFile(f.input, 'first row'); }
    return report;
  };
  const result = await runDelivery({ ...f, verify });
  assert.deepEqual(f.records.map(r => r.next_action), ['reverify', 'repair']);
  assert.equal(result.result, 'failed');
});

test('a changed acceptance baseline never passes even after a repair', async t => {
  const f = await fixture(t);
  const result = await runDelivery({ ...f, actions: { repair: () => writeFile(f.expected, 'first row') } });
  assert.equal(result.result, 'failed');
  assert(f.records.at(-1).problems.some(p => p.check === 'acceptance'));
});

test('resume preserves budget and diagnoses instead of repeating repairs', async t => {
  const f = await fixture(t);
  const first = await runDelivery(f);
  assert.equal(first.next_action, 'repair');
  const calls = [];
  const result = await runDelivery({ ...f, history: [first], actions: {
    repair: () => calls.push('repair'), diagnose: () => calls.push('diagnose'),
  } });
  assert.equal(result.next_action, 'stop-and-report');
  assert.deepEqual(calls, ['diagnose', 'diagnose']);
  assert.equal(f.records.length, 4);
  assert.equal((await runDelivery({ ...f, history: f.records })).next_action, 'stop-and-report');
  assert.equal(f.records.length, 4);
});

test('a decision, missing handler or different contract cannot trigger side effects', async t => {
  const f = await fixture(t);
  f.contract.decisions.push({ id: 'permission', question: 'Can staff export?', resolved: false });
  const result = await runDelivery({ ...f, actions: { 'request-decision': () => assert.fail() } });
  assert.equal(result.next_action, 'request-decision');
  assert.equal(result.contract_sha256, digest(f.contract));
  f.contract.outcome = 'another job';
  await assert.rejects(runDelivery({ ...f, history: [result] }), /history/);
});

test('environment recovery is scoped and cross-service evidence cannot be simulated', async t => {
  const f = await fixture(t);
  f.contract.checks[0].evidence_level = 'cross-service';
  await writeFile(f.input, 'all rows');
  let unavailable = true;
  const verify = async args => {
    const report = await f.verify(args);
    if (unavailable) report.checks[0].result = 'blocked';
    return report;
  };
  const result = await runDelivery({ ...f, verify, actions: {
    'resolve-environment': () => { unavailable = false; },
  } });
  assert.equal(unavailable, false);
  assert.equal(result.result, 'failed');
  assert.notEqual(result.next_action, 'deliver');
});

test('resume does not trust stale success', async t => {
  const f = await fixture(t);
  await writeFile(f.input, 'all rows');
  const result = await runDelivery(f);
  await writeFile(f.input, 'first row');
  assert.equal((await runDelivery({ ...f, history: [result] })).next_action, 'repair');
});

test('a runner launch error is recorded, recovered and verified without leaking stderr', async t => {
  const f = await fixture(t);
  await writeFile(f.input, 'all rows');
  let online = false;
  const verify = async args => {
    if (!online) throw new Error('sensitive runner stderr');
    return f.verify(args);
  };
  const result = await runDelivery({ ...f, verify, actions: {
    'resolve-environment': () => { online = true; },
  } });
  assert.deepEqual(f.records.map(entry => entry.next_action), ['resolve-environment', 'deliver']);
  assert.equal(result.result, 'passed');
  assert(!JSON.stringify(f.records).includes('sensitive'));
});

test('changes to a second consumer reopen its requirement even after a successful run', async t => {
  const f = await fixture(t);
  const client = join(f.root, 'consumer.txt');
  await writeFile(f.input, 'all rows');
  await writeFile(client, 'all rows');
  f.contract.inputs.push('consumer.txt');
  f.contract.checks.push({ id: 'consumer', kind: 'test', evidence_level: 'fixture', covers: ['AC-2'] });
  const verify = async args => {
    const report = await f.verify(args);
    const ok = (await readFile(client, 'utf8')) === (await readFile(f.input, 'utf8'));
    const path = 'client-' + args.attempt;
    await writeFile(join(f.root, path), String(ok));
    report.checks.push({ id: 'consumer', source: 'program', covers: ['AC-2'], evidence_level: 'fixture',
      result: ok ? 'passed' : 'failed', details: 'compare client result',
      artifacts: [{ path, sha256: await fileDigest(join(f.root, path)) }] });
    return report;
  };
  const initial = await runDelivery({ ...f, verify });
  assert.equal(initial.next_action, 'deliver');
  await writeFile(client, 'first row');
  const result = await runDelivery({ ...f, verify, history: [initial], actions: {
    repair: async entry => {
      assert.deepEqual(entry.problems.map(p => p.check), ['consumer']);
      await writeFile(client, 'all rows');
    },
  } });
  assert.equal(result.result, 'passed');
  assert.deepEqual(f.records.map(entry => entry.next_action), ['deliver', 'repair', 'deliver']);
});


test('plan orders dependencies, repairs, verifies and continues independent work', async t => {
  const make = async id => {
    const f = await fixture(t);
    f.contract.id = id;
    return { ...f, actions: { repair: () => writeFile(f.input, 'all rows') } };
  };
  const independent = await make('independent'), consumer = await make('consumer');
  const denied = await make('gated'), deferred = await make('deferred');
  consumer.requires = ['independent'];
  deferred.requires = ['gated'];
  let calls = 0;
  denied.execute = () => { calls++; };
  consumer.execute = () => { calls++; };
  consumer.authorized = true;
  const events = [];
  const result = await runPlan({ tasks: [consumer, deferred, denied, independent], record: v => events.push(v) });
  assert.deepEqual(result.steps, { gated:'authorization', independent:'deliver', consumer:'deliver', deferred:'dependency' });
  assert.equal(calls, 1);
  assert.equal(result.complete, false);
  assert.deepEqual(events.filter(e => e.id === 'consumer').map(e => e.state), ['started','checked','checked']);
});

test('recovery uses readback and never replays a timed-out external action', async t => {
  const f = await fixture(t);
  let writes = 0;
  const task = { ...f, authorized:true, execute: () => { writes++; throw Error('unknown'); } };
  const args = { tasks:[task], record:()=>{} };
  assert.equal((await runPlan(args)).steps.export, 'reconcile');
  await writeFile(f.input, 'all rows');
  assert.equal((await runPlan({ ...args, started:['export'] })).complete, false);
  task.readback = () => 'confirmed';
  assert.equal((await runPlan({ ...args, started:['export'] })).complete, true);
  assert.equal(writes, 1);
});

test('a failed automatic recheck without a repair handler blocks dependent results', async t => {
  const a = await fixture(t), b = await fixture(t);
  b.contract.id = 'consumer';
  await writeFile(a.input,'all rows');
  await writeFile(b.input,'all rows');
  const task = { ...b, authorized:true, requires:['export'], execute: () => writeFile(a.input,'stale') };
  const outcome = await runPlan({tasks:[a,task], record:()=>{}});
  assert.deepEqual(outcome.steps,{export:'repair', consumer:'dependency'});
  await assert.rejects(runPlan({tasks:[{ ...a, requires:['absent'] }],record:()=>{}}),/dependency/);
});

test('failed readback or repair blocks only that chain, journal failures stop the plan', async t => {
  const a = await fixture(t), b = await fixture(t), c = await fixture(t);
  b.contract.id = 'repair';
  c.contract.id = 'independent';
  await writeFile(c.input, 'all rows');
  const fail = () => { throw Error('unavailable'); };
  const tasks = [{ ...a, execute: fail, readback: fail }, { ...b, actions: { repair: fail } }, c];
  const result = await runPlan({ tasks, started:['export'], record:()=>{} });
  assert.deepEqual(result.steps, {export:'reconcile', repair:'reconcile', independent:'deliver'});
  await assert.rejects(runPlan({tasks:[c],record:fail}), /unavailable/);
});

test('preflight rejects a bad later runner before writes, artifacts must stay intact', async t => {
  const a = await fixture(t), b = await fixture(t);
  b.contract.id = 'later';
  let writes = 0;
  const task = {...a, authorized:true, execute:()=>{writes++;}};
  await assert.rejects(runPlan({tasks:[task, {...b, verify:null}],record:()=>{}}), /verify/);
  assert.equal(writes, 0);
  await writeFile(a.input, 'all rows');
  await writeFile(b.input, 'all rows');
  const erase = () => rm(join(a.root, 'actual-1'));
  const result = await runPlan({tasks:[a,{...b,authorized:true,execute:erase}],record:()=>{}});
  assert.deepEqual(result.steps, {export:'deliver',later:'deliver'});
  assert.equal(await readFile(join(a.root,'actual-2'),'utf8'),'true');
});

test('lost response is reconciled immediately and the next task proceeds without another prompt', async t => {
  const a = await fixture(t), b = await fixture(t);
  b.contract.id = 'acceptance';
  const events = [];
  const first = { ...a, authorized:true, execute:async () => {
    await writeFile(a.input, 'all rows');
    throw Error('lost response');
  }, readback:async () => await readFile(a.input,'utf8') === 'all rows' ? 'confirmed' : 'unknown' };
  const last = { ...b, requires:['export'], authorized:true, execute:()=>writeFile(b.input,'all rows') };
  const done = await runPlan({tasks:[last, first],record:e=>events.push(e)});
  assert.equal(done.complete, true);
  assert.deepEqual(events.map(e=>[e.id,e.state]), [
    ['export','started'],['export','checked'],['acceptance','started'],['acceptance','checked']]);
  const pending = await runPlan({tasks:[a],started:['export'],record:()=>{}});
  assert.equal(pending.steps.export, 'reconcile');
});

test('late drift repairs the producer and revalidates its consumer without repeating either write', async t => {
  const producer = await fixture(t), consumer = await fixture(t);
  consumer.contract.id = 'consumer';
  const writes = [], events = [];
  const tasks = [
    { ...producer, authorized:true, execute:async () => {
      writes.push('producer');
      await writeFile(producer.input, 'all rows');
    }, actions:{ repair:()=>writeFile(producer.input, 'all rows') } },
    { ...consumer, requires:['export'], authorized:true, execute:async () => {
      writes.push('consumer');
      await writeFile(consumer.input,'all rows');
      await writeFile(producer.input,'partial');
    } },
  ];
  const result = await runPlan({ tasks, record:e=>events.push(e) });
  assert.equal(result.complete,true);
  assert.deepEqual(writes,['producer','consumer']);
  assert.deepEqual(events.filter(e=>e.state==='reverify').map(e=>e.id),['export','consumer']);
  assert.deepEqual(events.filter(e=>e.id==='export' && e.attempt).map(e=>e.attempt.next_action),
    ['deliver','repair','deliver']);
  assert.equal(await readFile(join(consumer.root,'actual-2'),'utf8'),'true');
});

test('repeated evidence drift stops at the original budget and is recorded', async t => {
  const f = await fixture(t);
  await writeFile(f.input,'all rows');
  const events = [];
  const result = await runPlan({tasks:[f],record:async e=>{
    events.push(e);
    if (e.state==='checked') await rm(join(f.root,'actual-'+e.attempt.attempt));
  }});
  assert.equal(result.complete,false);
  assert.equal(events.filter(e=>e.state==='checked').length,f.contract.repair_policy.max_attempts);
  assert.equal(events.at(-1).state,'stop-and-report');
});

test('a returned transport call cannot overrule its own negative readback', async t => {
  const f = await fixture(t);
  await writeFile(f.input,'all rows');
  const events=[];
  const result=await runPlan({tasks:[{...f,authorized:true,execute:()=>{},readback:()=> 'pending'}],
    record:e=>events.push(e)});
  assert.equal(result.steps.export,'reconcile');
  assert.deepEqual(events.map(e=>e.state),['started','reconcile']);
});
