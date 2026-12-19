import type { Level } from './placement.ts';
import type { DailyWord, WordProgress } from './srs.ts';
import { selectDailyWords } from './srs.ts';

export interface PlanResource {
  id: string; title: string; provider: string; url: string; skill: string;
  levels: string[]; minutes: number; steps: string[]; role: string; reachability: string;
  custom?: boolean; replaced?: boolean;
}
export interface PlanLog {
  date: string; skill: string; resourceId: string; completedAt: number;
  ratingType: string; ratingValue: string; plannedMinutes?: number;
}
export interface PlanTask {
  skill: string; title: string; minutes: number; resource: PlanResource | null;
  alternatives: PlanResource[]; completed: boolean; ratingValue: string;
}
export interface TodayPlan<T extends DailyWord> {
  vocab: { due: T[]; fresh: T[]; queue: T[]; minutes: number; completed: boolean; learned: number };
  tasks: PlanTask[]; completedCount: number;
}

export function localDate(now: number): string {
  const value = new Date(now);
  return `${value.getFullYear()}-${String(value.getMonth() + 1).padStart(2, '0')}-${String(value.getDate()).padStart(2, '0')}`;
}

function lastUsedAt(logs: PlanLog[], skill: string, id: string): number {
  let latest = -1;
  for (const log of logs) {
    if (log.skill === skill && log.resourceId === id && log.completedAt > latest) latest = log.completedAt;
  }
  return latest;
}

// Built-in reachable primaries rotate least-recently-used first. Only when a
// learner deleted every built-in primary for that skill and level do their own
// links (or a reachable built-in backup) take the main slot, so the task never
// goes empty after resources are removed.
export function selectPrimaryResource<T extends PlanResource>(resources: T[], logs: PlanLog[],
  skill: string, level: string): T | null {
  let pool: T[] = resources.filter((item) => item.skill === skill && item.role === 'primary' &&
    item.reachability === 'reachable' && item.levels.includes(level));
  if (!pool.length) {
    pool = resources.filter((item) => item.skill === skill && item.levels.includes(level) &&
      (item.role === 'custom' || (item.role === 'backup' && item.reachability === 'reachable')));
  }
  if (!pool.length) return null;
  // A pool of 2-4 necessarily repeats before 14 days, but never before exhaustion.
  pool.sort((a, b) => lastUsedAt(logs, skill, a.id) - lastUsedAt(logs, skill, b.id) || a.id.localeCompare(b.id));
  return pool[0];
}

export function buildTodayPlan<T extends DailyWord>(today: number, level: Level,
  dailyMinutes: number, words: T[], progressMap: Record<string, WordProgress>,
  logs: PlanLog[], resources: PlanResource[], newWordsPerDay?: number): TodayPlan<T> {
  const selection = selectDailyWords(words, progressMap, level, today, newWordsPerDay);
  const date = localDate(today);
  const todayLogs = logs.filter((log) => log.date === date);
  const vocabLogs = todayLogs.filter((log) => log.skill === 'vocab');
  const vocabCompleted = todayLogs.some((log) => log.skill === 'vocab_done');
  const vocabMinutes = Math.max(3, Math.round(dailyMinutes * 0.3));
  const tasks: PlanTask[] = [];
  for (const skill of ['listening', 'speaking', 'reading']) {
    const selected = selectPrimaryResource(resources, logs, skill, level);
    const completedLog = todayLogs.find((log) => log.skill === skill);
    const primary = completedLog ? resources.find((item) => item.id === completedLog.resourceId) || selected : selected;
    // Learner-added links are normally offered as alternatives only; they never
    // join the primary rotation while built-in primaries remain available.
    const alternatives = resources.filter((item) => item.skill === skill && item.levels.includes(level) &&
      item.id !== primary?.id && (item.role === 'primary' || item.role === 'backup' || item.role === 'custom'));
    const fallbackMinutes = Math.max(2, Math.round((dailyMinutes - vocabMinutes) / 3));
    tasks.push({ skill, title: skill === 'listening' ? '听力' : skill === 'speaking' ? '口语' : '阅读',
      minutes: primary ? primary.minutes : fallbackMinutes, resource: primary || null,
      alternatives, completed: completedLog !== undefined,
      ratingValue: completedLog ? completedLog.ratingValue : '' });
  }
  // Resource minutes describe the full external lesson. Scale the suggested
  // app task slices to the user's chosen daily budget (15/25/35 minutes).
  const remaining = Math.max(6, dailyMinutes - vocabMinutes);
  const weightTotal = tasks.reduce((sum, task) => sum + task.minutes, 0);
  let assigned = 0;
  for (let index = 0; index < tasks.length; index++) {
    const minutes = index === tasks.length - 1 ? remaining - assigned :
      Math.max(2, Math.round(remaining * tasks[index].minutes / weightTotal));
    tasks[index].minutes = minutes;
    assigned += minutes;
  }
  return { vocab: { due: selection.due, fresh: selection.fresh, queue: selection.queue,
    minutes: vocabMinutes, completed: vocabCompleted, learned: vocabLogs.length },
    tasks, completedCount: (vocabCompleted ? 1 : 0) + tasks.filter((task) => task.completed).length };
}
