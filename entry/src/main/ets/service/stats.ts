import type { PlanLog } from './plan.ts';
import { localDate } from './plan.ts';
import type { WordProgress } from './srs.ts';
import { isDue } from './srs.ts';

// Study statistics are derived only from local study_log rows and word_progress.
// Only the four daily tasks count toward a day: vocabulary (one vocab_done
// summary row per finished session; per-word 'vocab' rows are ignored), and
// listening / speaking / reading (any row with that skill).
export const TASK_SKILLS: string[] = ['vocab_done', 'listening', 'speaking', 'reading'];

export interface DayStat {
  date: string;
  completed: number;
  minutes: number;
  vocab: boolean;
  listening: boolean;
  speaking: boolean;
  reading: boolean;
}

export interface StudyStats {
  today: string;
  streak: number;
  longestStreak: number;
  studyDays: number;
  totalMinutes: number;
  totalTasks: number;
  skillDays: Record<string, number>;
  learned: number;
  mastered: number;
  learning: number;
  due: number;
  days: Record<string, DayStat>;
}

export interface HeatCell {
  date: string;
  day: number;
  level: number;
  inMonth: boolean;
  isToday: boolean;
}

function parseDate(date: string): Date {
  const parts = date.split('-');
  return new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
}

export function shiftDate(date: string, deltaDays: number): string {
  const value = parseDate(date);
  value.setDate(value.getDate() + deltaDays);
  return localDate(value.getTime());
}

function plannedMinutesOf(log: PlanLog): number {
  const value = typeof log.plannedMinutes === 'number' ? log.plannedMinutes : 0;
  return value > 0 ? value : 0;
}

// Repeated submissions of the same task on one day do not double count tasks
// or minutes: a task counts once, and its minutes are the largest planned value.
export function buildDayStats(logs: PlanLog[]): Record<string, DayStat> {
  const days: Record<string, DayStat> = {};
  const maxMinutes: Record<string, number> = {};
  for (const log of logs) {
    const taskIndex = TASK_SKILLS.indexOf(log.skill);
    if (taskIndex < 0) continue;
    let day = days[log.date];
    if (!day) {
      day = { date: log.date, completed: 0, minutes: 0, vocab: false, listening: false,
        speaking: false, reading: false };
      days[log.date] = day;
    }
    if (taskIndex === 0) day.vocab = true;
    else if (taskIndex === 1) day.listening = true;
    else if (taskIndex === 2) day.speaking = true;
    else day.reading = true;
    const key = log.date + '|' + log.skill;
    const minutes = plannedMinutesOf(log);
    if (!(key in maxMinutes) || minutes > maxMinutes[key]) maxMinutes[key] = minutes;
  }
  for (const date of Object.keys(days)) {
    const day = days[date];
    day.completed = (day.vocab ? 1 : 0) + (day.listening ? 1 : 0) + (day.speaking ? 1 : 0) +
      (day.reading ? 1 : 0);
    let total = 0;
    for (const skill of TASK_SKILLS) {
      const key = date + '|' + skill;
      if (key in maxMinutes) total += maxMinutes[key];
    }
    day.minutes = total;
  }
  return days;
}

export function buildStudyStats(today: number, logs: PlanLog[],
  progressMap: Record<string, WordProgress>): StudyStats {
  const todayDate = localDate(today);
  const days = buildDayStats(logs);
  const studyDates = Object.keys(days).filter((date) => days[date].completed > 0).sort();
  const skillDays: Record<string, number> = { vocab: 0, listening: 0, speaking: 0, reading: 0 };
  let totalMinutes = 0;
  let totalTasks = 0;
  let longestStreak = 0;
  let run = 0;
  let previous = '';
  for (const date of studyDates) {
    const day = days[date];
    if (day.vocab) skillDays.vocab++;
    if (day.listening) skillDays.listening++;
    if (day.speaking) skillDays.speaking++;
    if (day.reading) skillDays.reading++;
    totalMinutes += day.minutes;
    totalTasks += day.completed;
    run = previous && shiftDate(previous, 1) === date ? run + 1 : 1;
    if (run > longestStreak) longestStreak = run;
    previous = date;
  }
  // Current streak ends today when today is a study day, otherwise yesterday
  // (so the streak is not lost while the day is still in progress).
  let cursor = days[todayDate] && days[todayDate].completed > 0 ? todayDate : shiftDate(todayDate, -1);
  let streak = 0;
  while (days[cursor] && days[cursor].completed > 0) {
    streak++;
    cursor = shiftDate(cursor, -1);
  }
  let learned = 0;
  let mastered = 0;
  let due = 0;
  for (const word of Object.keys(progressMap)) {
    const progress = progressMap[word];
    learned++;
    if (progress.status === 'mastered') mastered++;
    if (isDue(progress, today)) due++;
  }
  return {
    today: todayDate, streak, longestStreak, studyDays: studyDates.length,
    totalMinutes, totalTasks, skillDays, learned, mastered, learning: learned - mastered,
    due, days
  };
}

// Calendar grid for one month (Monday first), padded with empty cells to full
// weeks. level is the number of completed daily tasks (0-4) for that date.
export function buildMonthHeatmap(year: number, month: number, today: number,
  days: Record<string, DayStat>): HeatCell[] {
  const first = new Date(year, month - 1, 1);
  const offset = (first.getDay() + 6) % 7;
  const daysInMonth = new Date(year, month, 0).getDate();
  const totalCells = Math.ceil((offset + daysInMonth) / 7) * 7;
  const todayDate = localDate(today);
  const cells: HeatCell[] = [];
  for (let index = 0; index < totalCells; index++) {
    const dayNumber = index - offset + 1;
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      cells.push({ date: '', day: 0, level: 0, inMonth: false, isToday: false });
      continue;
    }
    const date = `${year}-${String(month).padStart(2, '0')}-${String(dayNumber).padStart(2, '0')}`;
    const stat = days[date];
    const completed = stat ? stat.completed : 0;
    cells.push({
      date, day: dayNumber, level: Math.max(0, Math.min(4, completed)),
      inMonth: true, isToday: date === todayDate
    });
  }
  return cells;
}

export function chunkWeeks(cells: HeatCell[]): HeatCell[][] {
  const weeks: HeatCell[][] = [];
  for (let index = 0; index < cells.length; index += 7) weeks.push(cells.slice(index, index + 7));
  return weeks;
}
