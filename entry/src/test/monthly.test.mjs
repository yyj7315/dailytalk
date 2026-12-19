import test from 'node:test';
import assert from 'node:assert/strict';
import {
  cycleDueFromStart, nextMonthlyDue, isMonthlyDue, effectiveNewWords,
  selectMonthlyTargets, buildMonthlyQuestions, gradeMonthly, listeningScore,
  readingScore, selfAverage, periodProgress, evaluateMonthly, nextLevel, localDayDiff
} from '../main/ets/service/monthly.ts';

const words = [];
for (let band = 1; band <= 5; band++) {
  for (let i = 1; i <= 30; i++) {
    const rank = (band - 1) * 30 + i;
    words.push({ word: `w${band}_${i}`, translation: `释义${rank}`, rank, band });
  }
}
const progress = (over = {}) => ({ status: 'learning', stage: 1, ease: 2.5, dueAt: 0,
  reviewCount: 1, lapseCount: 0, firstLearnedAt: 1, ...over });
const log = (date, skill, minutes = 0) => ({ date, skill, resourceId: '', completedAt: 0,
  ratingType: '', ratingValue: '', plannedMinutes: minutes });
const today = new Date(2026, 11, 19, 12).getTime();

test('monthly cycle: due 30 days after start, crosses month and leap year boundaries', () => {
  assert.equal(nextMonthlyDue(0), 30 * 86400000);
  assert.equal(isMonthlyDue(1000, 999), false);
  assert.equal(isMonthlyDue(1000, 1000), true);
  assert.equal(isMonthlyDue(0, 999999), false);
  assert.equal(cycleDueFromStart(''), 0);
  assert.equal(cycleDueFromStart('bad'), 0);
  // 2028 is a leap year: Feb 1 + 30 days = Mar 2.
  assert.equal(cycleDueFromStart('2028-02-01'), new Date(2028, 2, 2).getTime());
  // Dec 19 + 30 days = Jan 18 next year.
  assert.equal(cycleDueFromStart('2026-12-19'), new Date(2027, 0, 18).getTime());
  assert.equal(localDayDiff('2026-12-19', '2027-01-18'), 30);
});

test('consolidation boost halves new words with a floor of 2 and expires', () => {
  assert.equal(effectiveNewWords(12, 2000, 1000), 6);
  assert.equal(effectiveNewWords(6, 2000, 1000), 3);
  assert.equal(effectiveNewWords(3, 2000, 1000), 2);
  assert.equal(effectiveNewWords(12, 2000, 2000), 12);
  assert.equal(effectiveNewWords(12, 0, 1000), 12);
});

test('selection: 12 due-first review words plus 8 next-band probe words, no duplicates', () => {
  const map = {};
  for (let i = 1; i <= 20; i++) {
    const word = words[i - 1].word; // band 1
    map[word] = progress({ dueAt: i <= 5 ? 0 : new Date(2027, 0, 10).getTime(), lapseCount: 6 - i });
  }
  const targets = selectMonthlyTargets(words, map, 'A1', today);
  assert.equal(targets.length, 20);
  const reviews = targets.filter((t) => t.kind === 'review');
  const probes = targets.filter((t) => t.kind === 'probe');
  assert.equal(reviews.length, 12);
  assert.equal(probes.length, 8);
  // The 5 due words come first.
  for (let i = 0; i < 5; i++) assert.equal(reviews[i].item.word, words[i].word);
  // Every probe is unlearned and from the next level's bands (A2: 2-3).
  for (const probe of probes) {
    assert.equal(map[probe.item.word], undefined);
    assert.ok(probe.item.band === 2 || probe.item.band === 3);
  }
  assert.equal(new Set(targets.map((t) => t.item.word)).size, 20);
});

test('selection with few learned words shrinks review slots and fills probe slots', () => {
  const map = { [words[0].word]: progress({ dueAt: 0 }) };
  const targets = selectMonthlyTargets(words, map, 'B2', today);
  assert.equal(targets.length, 20);
  assert.equal(targets.filter((t) => t.kind === 'review').length, 1);
  assert.equal(targets.filter((t) => t.kind === 'probe').length, 19);
  for (const probe of targets.filter((t) => t.kind === 'probe')) {
    assert.notEqual(probe.item.word, words[0].word);
  }
});

test('questions: 4 unique options containing the correct translation, deterministic', () => {
  const map = { [words[0].word]: progress({ dueAt: 0 }), [words[1].word]: progress({ dueAt: 0 }) };
  const targets = selectMonthlyTargets(words, map, 'A2', today);
  const questions = buildMonthlyQuestions(targets, words);
  assert.equal(questions.length, 20);
  for (const question of questions) {
    assert.equal(question.options.length, 4);
    assert.equal(new Set(question.options).size, 4);
    assert.ok(question.options.includes(question.correct));
    assert.equal(question.kind, targets.find((t) => t.item.word === question.word).kind);
  }
  const again = buildMonthlyQuestions(targets, words);
  assert.deepEqual(again, questions);
});

test('questions: throws when there are not enough distinct translations for distractors', () => {
  const tiny = [
    { word: 'a', translation: '甲', rank: 1, band: 1 },
    { word: 'b', translation: '乙', rank: 2, band: 1 }
  ];
  assert.throws(() => buildMonthlyQuestions([{ item: tiny[0], kind: 'review' }], tiny), /distractors/);
});

test('grading: score is the rounded percentage of correct answers', () => {
  const questions = buildMonthlyQuestions(
    selectMonthlyTargets(words, { [words[0].word]: progress({ dueAt: 0 }) }, 'A2', today), words);
  const answers = questions.map((q, i) => (i < 15 ? q.correct : (q.options.find((o) => o !== q.correct) || '')));
  assert.deepEqual(gradeMonthly(questions, answers), { correct: 15, total: 20, score: 75 });
  assert.deepEqual(gradeMonthly([], []), { correct: 0, total: 0, score: 0 });
  assert.equal(gradeMonthly(questions, questions.map((q) => q.correct)).score, 100);
  assert.equal(gradeMonthly(questions, []).score, 0);
});

test('self ratings: listening/reading map to 1/3/5 and speaking averages three stars', () => {
  assert.equal(listeningScore('听懂 <30%'), 1);
  assert.equal(listeningScore('听懂 30–70%'), 3);
  assert.equal(listeningScore('听懂 >70%'), 5);
  assert.equal(listeningScore(''), 0);
  assert.equal(readingScore('理解 <50%'), 1);
  assert.equal(readingScore('理解 50–80%'), 3);
  assert.equal(readingScore('理解 >80%'), 5);
  assert.equal(readingScore(''), 0);
  assert.equal(selfAverage({ listening: '听懂 >70%', reading: '理解 >80%', fluency: 5, vocabulary: 5, intelligibility: 5 }), 5);
  assert.equal(selfAverage({ listening: '听懂 30–70%', reading: '理解 50–80%', fluency: 4, vocabulary: 4, intelligibility: 4 }), 3.33);
  assert.equal(selfAverage({ listening: '听懂 <30%', reading: '理解 <50%', fluency: 1, vocabulary: 1, intelligibility: 1 }), 1);
});

test('period progress: 30-day window ending today, clipped to start date, only 4 tasks/day count', () => {
  const logs = [];
  for (let i = 1; i <= 4; i++) logs.push(log('2026-12-18', ['vocab_done', 'listening', 'speaking', 'reading'][i - 1], 5));
  for (let i = 1; i <= 3; i++) logs.push(log('2026-12-19', ['vocab_done', 'listening', 'speaking'][i - 1], 5));
  logs.push(log('2026-12-20', 'listening', 5)); // future date, outside window
  logs.push(log('2026-11-01', 'listening', 5)); // older than 30 days
  const all = periodProgress(today, '', logs);
  assert.equal(all.end, '2026-12-19');
  assert.equal(all.start, '2026-11-20');
  assert.equal(all.days, 30);
  assert.equal(all.completed, 7);
  assert.equal(all.possible, 120);
  assert.equal(all.studyDays, 2);
  assert.equal(all.rate, 7 / 120);

  const fresh = periodProgress(today, '2026-12-18', logs);
  assert.equal(fresh.start, '2026-12-18');
  assert.equal(fresh.days, 2);
  assert.equal(fresh.possible, 8);
  assert.equal(fresh.rate, 7 / 8);

  const futureStart = periodProgress(today, '2026-12-25', logs);
  assert.equal(futureStart.start, '2026-11-20');
});

test('evaluation: weighted total and upgrade / consolidate / keep rules', () => {
  // 80*0.6 + 100*0.2 + 100*0.2 = 88
  const up = evaluateMonthly('A1', 80, 1, 5);
  assert.equal(up.totalScore, 88);
  assert.equal(up.suggestion, 'upgrade');
  assert.equal(up.suggestedLevel, 'A2');

  // Boundaries: 79 vocab or 69% completion or 3.49 self => keep.
  assert.equal(evaluateMonthly('A2', 79, 1, 5).suggestion, 'keep');
  assert.equal(evaluateMonthly('A2', 80, 0.69, 5).suggestion, 'keep');
  assert.equal(evaluateMonthly('A2', 80, 1, 3.49).suggestion, 'keep');
  assert.equal(evaluateMonthly('A2', 80, 0.7, 3.5).suggestion, 'upgrade');
  assert.equal(evaluateMonthly('B1', 90, 0.8, 4.2).suggestedLevel, 'B2');

  // B2 is the top level: strong result keeps B2.
  const top = evaluateMonthly('B2', 95, 1, 5);
  assert.equal(top.suggestion, 'keep');
  assert.equal(top.suggestedLevel, 'B2');

  // Vocabulary below 50 consolidates even with perfect completion and self.
  const low = evaluateMonthly('A1', 49, 1, 5);
  assert.equal(low.suggestion, 'consolidate');
  assert.equal(low.suggestedLevel, 'A1');
  assert.ok(low.message.includes('巩固'));
  assert.equal(evaluateMonthly('A1', 50, 1, 5).suggestion, 'keep');
  assert.equal(nextLevel('B2'), '');
});
