import test from 'node:test';
import assert from 'node:assert/strict';
import { buildStudyStats, buildDayStats, buildMonthHeatmap, chunkWeeks, shiftDate }
  from '../main/ets/service/stats.ts';

const today = new Date(2026, 11, 19, 12).getTime(); // 2026-12-19 (Saturday)
const log = (date, skill, minutes = 0) => ({ date, skill, resourceId: '', completedAt: 0,
  ratingType: '', ratingValue: '', plannedMinutes: minutes });
const progress = (status, dueAt) => ({ status, stage: status === 'mastered' ? 5 : 1, ease: 2.5,
  dueAt, reviewCount: 1, lapseCount: 0, firstLearnedAt: 1 });
const dayStart = (y, m, d) => new Date(y, m - 1, d).getTime();

test('day stats count only the four daily tasks and ignore per-word vocab rows', () => {
  const days = buildDayStats([
    log('2026-12-19', 'vocab', 0), log('2026-12-19', 'vocab', 0), log('2026-12-19', 'vocab_done', 8),
    log('2026-12-19', 'listening', 6), log('2026-12-19', 'reading', 5)
  ]);
  assert.equal(days['2026-12-19'].completed, 3);
  assert.equal(days['2026-12-19'].vocab, true);
  assert.equal(days['2026-12-19'].speaking, false);
  assert.equal(days['2026-12-19'].minutes, 19);
});

test('duplicate submissions for one task in a day count once and keep the largest minutes', () => {
  const days = buildDayStats([
    log('2026-12-19', 'listening', 6), log('2026-12-19', 'listening', 9),
    log('2026-12-19', 'vocab_done', 8), log('2026-12-19', 'vocab_done', 8)
  ]);
  assert.equal(days['2026-12-19'].completed, 2);
  assert.equal(days['2026-12-19'].minutes, 17);
});

test('four completed tasks give level 4 and unknown skills are ignored', () => {
  const days = buildDayStats([
    log('2026-12-19', 'vocab_done', 8), log('2026-12-19', 'listening', 6),
    log('2026-12-19', 'speaking', 5), log('2026-12-19', 'reading', 6),
    log('2026-12-19', 'unknown_skill', 99)
  ]);
  assert.equal(days['2026-12-19'].completed, 4);
  assert.equal(days['2026-12-19'].minutes, 25);
});

test('streak counts back from today across month boundary and stops at a gap', () => {
  const stats = buildStudyStats(today, [
    log('2026-11-29', 'listening', 6), log('2026-11-30', 'vocab_done', 8),
    log('2026-12-01', 'listening', 6), log('2026-12-17', 'reading', 5),
    log('2026-12-18', 'listening', 6), log('2026-12-19', 'vocab_done', 8)
  ], {});
  assert.equal(stats.studyDays, 6);
  assert.equal(stats.streak, 3);
  assert.equal(stats.longestStreak, 3);
  assert.equal(stats.totalMinutes, 39);
  assert.equal(stats.totalTasks, 6);
});

test('current streak survives while today is unfinished, and empty stats are zero', () => {
  const stats = buildStudyStats(today, [
    log('2026-12-17', 'listening', 6), log('2026-12-18', 'reading', 5)
  ], {});
  assert.equal(stats.streak, 2);
  assert.equal(stats.longestStreak, 2);
  const empty = buildStudyStats(today, [], {});
  assert.equal(empty.streak, 0);
  assert.equal(empty.longestStreak, 0);
  assert.equal(empty.studyDays, 0);
  assert.equal(empty.totalMinutes, 0);
  assert.deepEqual(empty.skillDays, { vocab: 0, listening: 0, speaking: 0, reading: 0 });
});

test('longest streak tracks the best historical run and skill days count distinct days', () => {
  const stats = buildStudyStats(today, [
    log('2026-11-01', 'listening', 6), log('2026-11-01', 'reading', 5),
    log('2026-11-02', 'listening', 6), log('2026-11-03', 'vocab_done', 8),
    log('2026-11-04', 'listening', 6), log('2026-11-05', 'speaking', 5),
    log('2026-12-19', 'speaking', 5)
  ], {});
  assert.equal(stats.longestStreak, 5);
  assert.equal(stats.streak, 1);
  assert.equal(stats.skillDays.listening, 3);
  assert.equal(stats.skillDays.vocab, 1);
  assert.equal(stats.skillDays.speaking, 2);
  assert.equal(stats.skillDays.reading, 1);
});

test('vocabulary totals split mastered, learning and due today', () => {
  const map = {
    alpha: progress('mastered', dayStart(2026, 12, 25)),
    beta: progress('learning', dayStart(2026, 12, 19)),
    gamma: progress('learning', dayStart(2026, 12, 10)),
    delta: progress('learning', dayStart(2026, 12, 20))
  };
  const stats = buildStudyStats(today, [], map);
  assert.equal(stats.learned, 4);
  assert.equal(stats.mastered, 1);
  assert.equal(stats.learning, 3);
  assert.equal(stats.due, 2);
});

test('heatmap aligns Monday-first weeks for December 2026 and pads to full weeks', () => {
  const days = buildDayStats([
    log('2026-12-19', 'vocab_done', 8), log('2026-12-19', 'listening', 6),
    log('2026-12-01', 'reading', 5)
  ]);
  const cells = buildMonthHeatmap(2026, 12, today, days);
  assert.equal(cells.length, 35);
  assert.deepEqual(cells[0], { date: '', day: 0, level: 0, inMonth: false, isToday: false });
  assert.equal(cells[1].date, '2026-12-01');
  assert.equal(cells[1].level, 1);
  assert.equal(cells[19].date, '2026-12-19');
  assert.equal(cells[19].level, 2);
  assert.equal(cells[19].isToday, true);
  assert.equal(cells[20].isToday, false);
  assert.equal(cells[31].date, '2026-12-31');
  assert.equal(cells[32].inMonth, false);
  const weeks = chunkWeeks(cells);
  assert.equal(weeks.length, 5);
  assert.ok(weeks.every((week) => week.length === 7));
});

test('heatmap handles non-leap and leap February and months starting on Sunday', () => {
  const feb2026 = buildMonthHeatmap(2026, 2, today, {});
  assert.equal(feb2026.length, 35);
  assert.equal(feb2026[6].date, '2026-02-01');
  assert.equal(feb2026[6].day, 1); // Sunday is last column in Monday-first grid
  const feb2024 = buildMonthHeatmap(2024, 2, today, {});
  assert.equal(feb2024.filter((cell) => cell.inMonth).length, 29);
  assert.equal(feb2024.length, 35);
  const dec2026 = buildMonthHeatmap(2026, 12, today, {});
  assert.equal(dec2026.filter((cell) => cell.inMonth).length, 31);
});

test('shiftDate crosses month and year boundaries', () => {
  assert.equal(shiftDate('2026-12-31', 1), '2027-01-01');
  assert.equal(shiftDate('2027-01-01', -1), '2026-12-31');
  assert.equal(shiftDate('2024-02-28', 1), '2024-02-29');
  assert.equal(shiftDate('2026-02-28', 1), '2026-03-01');
});
