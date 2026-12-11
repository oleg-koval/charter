import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { publish, station } from './publish.mjs';

function fixture({ existing = false, stale = false, pending = false, unrelated = false, missing = false, billing = false,
  prBody = 'Current description', checkedBody = prBody, success = false, edited = false, otherBase = false, fork = false,
  foreignFirst = false, policy = null } = {}) {
  const pr = { number: 7, base: { sha: 'base' }, state: 'open', created_at: '2026-01-01', updated_at: '2026-01-03',
    body: prBody, html_url: 'https://github.com/owner/repo/pull/7', head: { sha: 'abc', ref: 'feature', repo: { id: 1 } } };
  const run = { id: 11, head_sha: 'abc', head_branch: 'feature', head_repository: { id: 1 },
    pull_requests: fork ? [] : [{ number: pr.number, base: { sha: otherBase ? 'different-base' : pr.base.sha } }],
    created_at: '2026-01-02', status: pending ? 'queued' : 'completed', conclusion: success ? 'success' : 'failure', html_url: 'https://github.com/owner/repo/actions/runs/11' };
  const createComment = mock.fn(async () => ({}));
  const updateComment = mock.fn(async () => ({}));
  const github = { rest: {
    pulls: { list: async () => ({ data: [pr] }), get: async () => ({ data: stale ? { ...pr, head: { ...pr.head, sha: 'new' } }
      : edited ? { ...pr, body: 'Edited while publishing' } : pr }) },
    actions: { listWorkflowRuns: async ({ workflow_id }) => {
      if (missing) throw Object.assign(new Error('Not Found'), { status: 404 });
      const own = workflow_id === 'charter-pr.yml' ? run : { ...run, id: 12 };
      return { data: { workflow_runs: foreignFirst ? [{ ...own, id: own.id + 100, pull_requests: [] }, own] : [own] } }; },
      listJobsForWorkflowRun: async ({ run_id }) => ({ data: [{ check_run_url: `https://api.github.com/repos/owner/repo/check-runs/${run_id}` }] }) },
    checks: { listAnnotations: async ({ check_run_id }) => ({ data: check_run_id > 100 ? [
      { title: 'Charter PR context', message: '8 base' },
    ] : billing ? [
      { annotation_level: 'failure', message: 'The job was not started because recent account payments have failed or your spending limit needs to be increased.' },
    ] : [
      { title: 'Charter finding', annotation_level: 'failure', message: 'Problem heading is missing | @owner' },
      { title: 'Charter waiver', annotation_level: 'notice', message: 'C2: No cast lint' },
      { title: 'Charter PR context', message: `7 ${otherBase ? 'different-base' : 'base'}` },
      ...(policy ? [{ title: 'Charter policy commit', message: policy }] : []),
      ...(check_run_id !== run.id || checkedBody === null ? [] : [{ title: 'Charter PR body SHA-256', annotation_level: 'notice',
        message: createHash('sha256').update(checkedBody).digest('hex') }]),
    ] }) },
    issues: { listComments: async () => ({ data: existing ? [
      { id: 99, user: { login: 'github-actions[bot]' }, body: '<!-- charter-flight-report -->old' },
    ] : [] }), createComment, updateComment },
  }, paginate: async (fn, args) => (await fn(args)).data };
  return { github, createComment, updateComment, core: { notice: mock.fn() }, context: {
    repo: { owner: 'owner', repo: 'repo' }, payload: { workflow_run: { event: 'pull_request', name: 'Charter', path: '.github/workflows/charter.yml',
      head_sha: 'abc', head_branch: 'feature', pull_requests: run.pull_requests,
      head_repository: { id: unrelated ? 2 : 1, owner: { login: 'owner' } } } },
  } };
}

test('creates one safe combined report from GitHub verdicts and annotations', async () => {
  const f = fixture();
  await publish(f);
  assert.equal(f.createComment.mock.callCount(), 1);
  const body = f.createComment.mock.calls[0].arguments[0].body;
  assert.match(body, /Changes are needed[\s\S]*Code checks[\s\S]*PR description/);
  assert.match(body, /Problem heading is missing/);
  assert.doesNotMatch(body, /@owner/);
  assert.equal((body.match(/\*\*C2\*\*/g) || []).length, 1);
});

test('updates the bot-owned report instead of creating comment spam', async () => {
  const f = fixture({ existing: true });
  await publish(f);
  assert.equal(f.createComment.mock.callCount(), 0);
  assert.equal(f.updateComment.mock.calls[0].arguments[0].comment_id, 99);
});

for (const options of [{ stale: true }, { unrelated: true }, { edited: true }]) {
  test(`skips stale heads and mismatched repositories: ${JSON.stringify(options)}`, async () => {
    const f = fixture(options);
    await publish(f);
    assert.equal(f.createComment.mock.callCount() + f.updateComment.mock.callCount(), 0);
  });
}

test('only a check of the current PR description can report a pass', async () => {
  for (const [checkedBody, label] of [['Current description', 'Passed'], ['Old description', 'Not run'], [null, 'Not run']]) {
    const f = fixture({ success: true, checkedBody, fork: true });
    await publish(f);
    assert.match(f.createComment.mock.calls[0].arguments[0].body,
      new RegExp(`PR description\\][^\\n]+\\| [🟢⚪] ${label}`, 'u'));
    assert.equal(f.core.notice.mock.callCount(), label === 'Passed' ? 0 : 1);
  }
});

test('a fork run for another PR does not hide a later run for this PR', async () => {
  const f = fixture({ fork: true, foreignFirst: true, success: true });
  await publish(f);
  assert.match(f.createComment.mock.calls[0].arguments[0].body, /PR description\][^\n]+\| 🟢 Passed/u);
});

test('the report names the commit that supplied the policy', async () => {
  const f = fixture({ success: true, policy: 'a'.repeat(40) });
  await publish(f);
  assert.match(f.createComment.mock.calls[0].arguments[0].body, new RegExp(`policy from ${'a'.repeat(40)}`));
});

test('pending and unavailable results never become a pass', async () => {
  const f = fixture({ pending: true });
  await publish(f);
  assert.match(f.createComment.mock.calls[0].arguments[0].body, /Checks are still running[\s\S]*PENDING/);
  assert.match(f.createComment.mock.calls[0].arguments[0].body, /Waiver register · UNAVAILABLE/);
  assert.equal(station({ name: 'Code', annotations: [] }).state, 'NOT RUN');
  assert.equal(station({ name: 'Code', run: { status: 'completed', conclusion: 'cancelled' }, annotations: [] }).state, 'CANCELLED');
});

test('missing workflow stays visible as NOT RUN', async () => {
  for (const options of [{ missing: true }, { otherBase: true, success: true }, { fork: true, otherBase: true, success: true }]) {
    const f = fixture(options);
    await publish(f);
    assert.match(f.createComment.mock.calls[0].arguments[0].body, /Check results are missing[\s\S]*NOT RUN/);
  }
});

test('native GitHub billing annotations produce owned recovery steps and a rerun command', async () => {
  const f = fixture({ billing: true });
  await publish(f);
  const body = f.createComment.mock.calls[0].arguments[0].body;
  assert.match(body, /GitHub blocked checks because of billing[\s\S]*Account owner:[\s\S]*Agent or maintainer:/);
  assert.match(body, /gh run rerun 11 --repo owner\/repo --failed/);
});
