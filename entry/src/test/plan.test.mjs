import test from 'node:test';
import assert from 'node:assert/strict';
import { buildTodayPlan, localDate } from '../main/ets/service/plan.ts';

const now = new Date(2026, 11, 19, 12).getTime();
const resource = (id, skill, role = 'primary') => ({ id, skill, role, title: id, provider: id,
  url: 'https://example.org', levels: ['B2'], minutes: 8, steps: [], reachability: 'reachable' });
const resources = [resource('l1', 'listening'), resource('l2', 'listening'),
  resource('s1', 'speaking'), resource('s2', 'speaking'), resource('r1', 'reading'),
  resource('r2', 'reading'), resource('rb', 'reading', 'backup')];
const plan = (logs = [], words = []) => buildTodayPlan(now, 'B2', 25, words, {}, logs, resources);
const log = (id, time) => ({ date: localDate(time), skill: 'listening', resourceId: id,
  completedAt: time, ratingType: 'comprehension', ratingValue: 'high' });

test('each of three resource skills has a task and vocabulary is fourth', () => {
  const p = plan();
  assert.deepEqual(p.tasks.map((task) => task.skill), ['listening', 'speaking', 'reading']);
  assert.equal(p.completedCount, 0); assert.equal(p.vocab.fresh.length, 0);
  assert.equal(p.vocab.minutes + p.tasks.reduce((sum, task) => sum + task.minutes, 0), 25);
});
test('least recently used rotates through pool before repeating', () => {
  assert.equal(plan().tasks[0].resource.id, 'l1');
  const one = [log('l1', now - 2 * 86400000)];
  assert.equal(plan(one).tasks[0].resource.id, 'l2');
  const two = [...one, log('l2', now - 86400000)];
  assert.equal(plan(two).tasks[0].resource.id, 'l1');
});
test('alternatives exclude selected main link and retain backup metadata', () => {
  const p = plan();
  assert.ok(p.tasks[2].alternatives.some((item) => item.id === 'rb'));
  for (const task of p.tasks) assert.ok(task.alternatives.every((item) => item.id !== task.resource.id));
});
test('today completion retains selected resource, and exhausted band is safe', () => {
  const todayLog = log('l2', now);
  const p = plan([todayLog], [{ word: 'fallback', rank: 2, band: 1 }]);
  assert.equal(p.tasks[0].resource.id, 'l2'); assert.equal(p.completedCount, 1);
  assert.equal(p.vocab.fresh[0].word, 'fallback');
});
test('replaced built-in keeps its primary slot and exposes the learner link', () => {
  const replaced = { ...resource('l1', 'listening'), replaced: true, url: 'https://mine.example/listen',
    provider: '我的替换' };
  const p = buildTodayPlan(now, 'B2', 25, [], {}, [], [replaced, resource('l2', 'listening')]);
  assert.equal(p.tasks[0].resource.id, 'l1');
  assert.equal(p.tasks[0].resource.url, 'https://mine.example/listen');
  assert.equal(p.tasks[0].resource.replaced, true);
});
test('learner resource takes the main slot only after every built-in primary is removed', () => {
  const mine = { ...resource('my1', 'listening', 'custom'), custom: true, reachability: 'custom' };
  const withPrimary = buildTodayPlan(now, 'B2', 25, [], {}, [], [resource('l1', 'listening'), mine]);
  assert.equal(withPrimary.tasks[0].resource.id, 'l1');
  assert.ok(withPrimary.tasks[0].alternatives.some((item) => item.id === 'my1'));
  const removed = buildTodayPlan(now, 'B2', 25, [], {}, [], [mine, resource('s1', 'speaking'),
    resource('r1', 'reading')]);
  assert.equal(removed.tasks[0].resource.id, 'my1');
  assert.ok(!removed.tasks[0].alternatives.some((item) => item.id === 'my1'));
});
test('blocked backups do not fill an empty primary slot', () => {
  const blocked = { ...resource('bb', 'listening', 'backup'), reachability: 'blocked' };
  const p = buildTodayPlan(now, 'B2', 25, [], {}, [], [blocked]);
  assert.equal(p.tasks[0].resource, null);
  assert.ok(p.tasks[0].alternatives.some((item) => item.id === 'bb'));
});
