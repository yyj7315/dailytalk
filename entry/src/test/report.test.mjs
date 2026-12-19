import test from 'node:test';
import assert from 'node:assert/strict';
import { buildMonthlyReport, reportSummary, suggestionLabel, REPORT_DISCLAIMER }
  from '../main/ets/service/report.ts';

const input = (over = {}) => ({
  startedAt: 1000, finishedAt: 2000, levelBefore: 'A1',
  periodStart: '2026-12-18', periodEnd: '2026-12-19', periodDays: 2,
  vocabCorrect: 18, vocabTotal: 20,
  completedTasks: 7, possibleTasks: 8, completionRate: 7 / 8,
  self: { listening: '听懂 >70%', reading: '理解 50–80%', fluency: 4, vocabulary: 4, intelligibility: 4 },
  listeningChecks: 3, readingChecks: 2,
  studyDays: 2, totalMinutes: 55, learned: 24, mastered: 0,
  ...over
});

test('report computes vocabulary score, self average and total from the weights', () => {
  const report = buildMonthlyReport(input());
  assert.equal(report.vocabScore, 90);
  assert.equal(report.selfAvg, 4);
  // 90*0.6 + 88*0.2 + (4/5*100)*0.2 = 54 + 17.6 + 16 = 87.6 -> 88
  assert.equal(report.totalScore, 88);
  assert.equal(report.suggestion, 'upgrade');
  assert.equal(report.suggestedLevel, 'A2');
  assert.equal(report.levelBefore, 'A1');
  assert.equal(report.levelAfter, '');
  assert.equal(report.version, 1);
  assert.equal(report.listeningRating, '听懂 >70%');
  assert.equal(report.readingRating, '理解 50–80%');
  assert.equal(report.fluency, 4);
  assert.equal(report.vocabStars, 4);
  assert.equal(report.intelligibility, 4);
  assert.equal(report.listeningChecks, 3);
  assert.equal(report.readingChecks, 2);
  assert.ok(report.message.includes('A2'));
});

test('report consolidates on low vocabulary and keeps otherwise', () => {
  const low = buildMonthlyReport(input({ vocabCorrect: 6 }));
  assert.equal(low.vocabScore, 30);
  assert.equal(low.suggestion, 'consolidate');
  assert.equal(low.suggestedLevel, 'A1');
  assert.ok(low.message.includes('巩固'));

  const keep = buildMonthlyReport(input({ vocabCorrect: 14, completionRate: 0.4, completedTasks: 3,
    possibleTasks: 8 }));
  assert.equal(keep.vocabScore, 70);
  assert.equal(keep.suggestion, 'keep');
  assert.equal(keep.suggestedLevel, 'A1');

  const empty = buildMonthlyReport(input({ vocabCorrect: 0, vocabTotal: 0 }));
  assert.equal(empty.vocabScore, 0);
  assert.equal(empty.suggestion, 'consolidate');
});

test('summary lines include weights, period, stats, conclusion and disclaimer', () => {
  const report = buildMonthlyReport(input());
  const lines = reportSummary(report);
  assert.ok(lines.length >= 7);
  assert.ok(lines[0].includes('88 分'));
  assert.ok(lines[0].includes('× 60%'));
  assert.ok(lines[1].includes('2026-12-18') && lines[1].includes('2026-12-19'));
  assert.ok(lines[2].includes('2 天') && lines[2].includes('55 分钟') && lines[2].includes('7 / 8'));
  assert.ok(lines[6].includes('结论'));
  assert.ok(lines[7].includes(REPORT_DISCLAIMER));
  assert.equal(suggestionLabel('upgrade'), '建议升级');
  assert.equal(suggestionLabel('consolidate'), '建议巩固');
  assert.equal(suggestionLabel('keep'), '保持');
  assert.equal(suggestionLabel('other'), '保持');
});
