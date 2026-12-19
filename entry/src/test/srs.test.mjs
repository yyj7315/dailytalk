import test from 'node:test';
import assert from 'node:assert/strict';
import { addLocalDays, isDue, reviewWord, selectDailyWords } from '../main/ets/service/srs.ts';

const now = new Date(2026, 11, 19, 12).getTime();
const base = (stage = 0, ease = 2.5) => ({ status: 'learning', stage, ease,
  dueAt: addLocalDays(now, 0), reviewCount: 1, lapseCount: 0, firstLearnedAt: now - 86400000 });

test('forgot moves two stages down, decreases ease and comes tomorrow', () => {
  const next = reviewWord(base(3), 'forgot', now);
  assert.equal(next.stage, 1); assert.equal(next.ease, 2.3);
  assert.equal(next.lapseCount, 1); assert.equal(next.dueAt, addLocalDays(now, 1));
  assert.equal(reviewWord(base(0), 'forgot', now).stage, 0);
});
test('fuzzy stays at stage and adds two days to current interval', () => {
  const next = reviewWord(base(1), 'fuzzy', now);
  assert.equal(next.stage, 1); assert.equal(next.ease, 2.5);
  assert.equal(next.dueAt, addLocalDays(now, 10)); // round(3*2.5)+2
});
test('known advances stage and reaches mastered at five', () => {
  const next = reviewWord(base(4), 'known', now);
  assert.equal(next.stage, 5); assert.equal(next.status, 'mastered');
  assert.equal(next.dueAt, addLocalDays(now, 75));
});
test('ease never drops below 1.3', () => {
  assert.equal(reviewWord(base(2, 1.3), 'forgot', now).ease, 1.3);
});
test('same-day repeat is ignored; next day due is admitted', () => {
  const first = reviewWord(null, 'forgot', now);
  assert.deepEqual(reviewWord(first, 'known', now + 3600000), first);
  assert.equal(isDue(first, now), false);
  assert.equal(isDue(first, addLocalDays(now, 1) + 3600000), true);
  assert.equal(reviewWord(first, 'known', addLocalDays(now, 1)).reviewCount, 2);
});
test('due selection caps at 30 and precedes new words', () => {
  const words = Array.from({ length: 45 }, (_, i) => ({ word: `w${i}`, rank: i + 1, band: 1 }));
  const map = Object.fromEntries(words.slice(0, 35).map((w) => [w.word, base()]));
  const selection = selectDailyWords(words, map, 'A1', now);
  assert.equal(selection.due.length, 30); assert.equal(selection.fresh.length, 6);
  assert.equal(selection.queue[0].word, 'w0'); assert.equal(selection.queue[30].word, 'w35');
});
test('new words sort by band and rank, skipping all existing progress', () => {
  const words = [
    { word: 'later', rank: 3001, band: 4 }, { word: 'b', rank: 2002, band: 3 },
    { word: 'a', rank: 2001, band: 3 }, { word: 'seen', rank: 2000, band: 3 }
  ];
  const selection = selectDailyWords(words, { seen: base() }, 'B1', now);
  assert.deepEqual(selection.fresh.map((item) => item.word), ['a', 'b', 'later']);
  assert.equal(selection.due[0].word, 'seen');
});
test('new-word defaults are A1=6, A2=8, B1=10, B2=12', () => {
  const words = Array.from({ length: 50 }, (_, i) => ({ word: `w${i}`, rank: i + 1, band: 5 }));
  for (const [level, count] of [['A1', 6], ['A2', 8], ['B1', 10], ['B2', 12]])
    assert.equal(selectDailyWords(words, {}, level, now).fresh.length, count);
});
