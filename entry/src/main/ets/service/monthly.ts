import type { Level } from './placement.ts';
import type { WordProgress } from './srs.ts';
import { isDue } from './srs.ts';
import type { PlanLog } from './plan.ts';
import { localDate } from './plan.ts';
import { shiftDate, buildDayStats } from './stats.ts';

// Monthly check: every 30 days from placement / last monthly check. The
// vocabulary paper has 20 four-option questions: up to 12 learned words
// (due reviews first) and the rest from the next level's word bands.
export const MONTHLY_CYCLE_DAYS = 30;
export const MONTHLY_CYCLE_MS = MONTHLY_CYCLE_DAYS * 86400000;
export const CONSOLIDATE_DAYS = 30;
export const CONSOLIDATE_MS = CONSOLIDATE_DAYS * 86400000;
export const MONTHLY_TOTAL_QUESTIONS = 20;
export const MONTHLY_REVIEW_SLOTS = 12;

export interface MonthlyWord {
  word: string;
  translation: string;
  rank: number;
  band: number;
}

export interface MonthlyTarget<T extends MonthlyWord> {
  item: T;
  kind: string;
}

export interface MonthlyQuestion {
  word: string;
  correct: string;
  options: string[];
  kind: string;
}

export interface MonthlyGrade {
  correct: number;
  total: number;
  score: number;
}

export interface MonthlySelf {
  listening: string;
  reading: string;
  fluency: number;
  vocabulary: number;
  intelligibility: number;
}

export interface PeriodProgress {
  start: string;
  end: string;
  days: number;
  completed: number;
  possible: number;
  rate: number;
  studyDays: number;
}

export interface MonthlyOutcome {
  totalScore: number;
  suggestion: string;
  suggestedLevel: string;
  message: string;
}

function parseLocalDate(date: string): Date {
  const parts = date.split('-');
  return new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
}

function isDateString(value: string): boolean {
  if (value.length !== 10) return false;
  const parts = value.split('-');
  if (parts.length !== 3) return false;
  for (const part of parts) {
    if (part.length === 0) return false;
    for (let index = 0; index < part.length; index++) {
      const code = part.charCodeAt(index);
      if (code < 48 || code > 57) return false;
    }
  }
  const date = parseLocalDate(value);
  return !isNaN(date.getTime()) && localDate(date.getTime()) === value;
}

export function localDayDiff(from: string, to: string): number {
  const a = parseLocalDate(from);
  const b = parseLocalDate(to);
  return Math.round((b.getTime() - a.getTime()) / 86400000);
}

export function cycleDueFromStart(startDate: string): number {
  if (!isDateString(startDate)) return 0;
  return parseLocalDate(startDate).getTime() + MONTHLY_CYCLE_MS;
}

export function nextMonthlyDue(finishedAt: number): number {
  return finishedAt + MONTHLY_CYCLE_MS;
}

export function isMonthlyDue(dueAt: number, now: number): boolean {
  return dueAt > 0 && now >= dueAt;
}

// While a consolidation month is active the daily new-word quota is halved
// (minimum 2), so due reviews take a larger share of the vocabulary task.
export function effectiveNewWords(base: number, boostUntil: number, now: number): number {
  const safeBase = Math.max(2, base);
  return now < boostUntil ? Math.max(2, Math.floor(safeBase / 2)) : safeBase;
}

export function nextLevel(level: Level): string {
  if (level === 'A1') return 'A2';
  if (level === 'A2') return 'B1';
  if (level === 'B1') return 'B2';
  return '';
}

function probeBands(level: Level): number[] {
  if (level === 'A1') return [2, 3];
  if (level === 'A2') return [3, 4];
  return [4, 5];
}

// Review words: learned words, due ones first, then most-lapsed, then
// soonest due, then lowest rank. Probe words: unlearned words from the next
// level's bands, spread across the pool by rank. Total stays 20 when the
// word list is large enough; with few learned words the review slots shrink.
export function selectMonthlyTargets<T extends MonthlyWord>(words: T[],
  progressMap: Record<string, WordProgress>, level: Level, now: number,
  total: number = MONTHLY_TOTAL_QUESTIONS,
  reviewSlots: number = MONTHLY_REVIEW_SLOTS): MonthlyTarget<T>[] {
  const targets: MonthlyTarget<T>[] = [];
  const used: Record<string, boolean> = {};
  const learned = words.filter((item) => progressMap[item.word] !== undefined);
  const reviewPool = learned.slice().sort((a, b) => {
    const pa = progressMap[a.word];
    const pb = progressMap[b.word];
    const da = isDue(pa, now) ? 0 : 1;
    const db = isDue(pb, now) ? 0 : 1;
    return da - db || pb.lapseCount - pa.lapseCount || pa.dueAt - pb.dueAt || a.rank - b.rank;
  });
  const reviewCount = Math.min(reviewSlots, reviewPool.length, total);
  for (let index = 0; index < reviewCount; index++) {
    const item = reviewPool[index];
    used[item.word] = true;
    const target: MonthlyTarget<T> = { item, kind: 'review' };
    targets.push(target);
  }
  const probeCount = total - targets.length;
  if (probeCount > 0) {
    const bands = probeBands(level);
    const pool: T[] = [];
    const add = (item: T): void => {
      if (used[item.word]) return;
      if (pool.indexOf(item) >= 0) return;
      pool.push(item);
    };
    for (const item of words) {
      if (bands.indexOf(item.band) >= 0 && progressMap[item.word] === undefined) add(item);
    }
    // Fallback only when the preferred pool is short: any other unlearned
    // word first, then learned words.
    if (pool.length < probeCount) {
      for (const item of words) {
        if (progressMap[item.word] === undefined) add(item);
      }
    }
    if (pool.length < probeCount) {
      for (const item of words) add(item);
    }
    pool.sort((a, b) => a.rank - b.rank || a.word.localeCompare(b.word));
    const picks = Math.min(probeCount, pool.length);
    for (let index = 0; index < picks; index++) {
      const item = pool[Math.floor(index * pool.length / picks)];
      if (used[item.word]) continue;
      used[item.word] = true;
      const target: MonthlyTarget<T> = { item, kind: 'probe' };
      targets.push(target);
    }
  }
  return targets;
}

function distractorTranslations(target: MonthlyWord, all: MonthlyWord[]): string[] {
  const unique: string[] = [];
  const addFrom = (sameBandOnly: boolean): void => {
    for (const item of all) {
      if (sameBandOnly && item.band !== target.band) continue;
      if (item.word === target.word) continue;
      if (item.translation.length === 0 || item.translation === target.translation) continue;
      if (unique.indexOf(item.translation) >= 0) continue;
      unique.push(item.translation);
    }
  };
  addFrom(true);
  if (unique.length < 3) addFrom(false);
  return unique;
}

export function buildMonthlyQuestions(targets: MonthlyTarget<MonthlyWord>[],
  all: MonthlyWord[]): MonthlyQuestion[] {
  const questions: MonthlyQuestion[] = [];
  for (let index = 0; index < targets.length; index++) {
    const target = targets[index].item;
    const unique = distractorTranslations(target, all);
    if (unique.length < 3) throw new Error('Not enough monthly distractors for ' + target.word);
    const offset = (index * 13 + target.rank) % unique.length;
    const picked: string[] = [target.translation, unique[offset], unique[(offset + 1) % unique.length],
      unique[(offset + 2) % unique.length]];
    const rotation = index % 4;
    const options = picked.slice(rotation).concat(picked.slice(0, rotation));
    questions.push({ word: target.word, correct: target.translation, options, kind: targets[index].kind });
  }
  return questions;
}

export function gradeMonthly(questions: MonthlyQuestion[], answers: string[]): MonthlyGrade {
  let correct = 0;
  for (let index = 0; index < questions.length; index++) {
    if (answers[index] === questions[index].correct) correct++;
  }
  const total = questions.length;
  return { correct, total, score: total > 0 ? Math.round(correct * 100 / total) : 0 };
}

export function listeningScore(rating: string): number {
  if (rating === '听懂 >70%') return 5;
  if (rating === '听懂 30–70%') return 3;
  return rating.length > 0 ? 1 : 0;
}

export function readingScore(rating: string): number {
  if (rating === '理解 >80%') return 5;
  if (rating === '理解 50–80%') return 3;
  return rating.length > 0 ? 1 : 0;
}

export function speakingScore(self: MonthlySelf): number {
  return (self.fluency + self.vocabulary + self.intelligibility) / 3;
}

export function selfAverage(self: MonthlySelf): number {
  const value = (listeningScore(self.listening) + readingScore(self.reading) + speakingScore(self)) / 3;
  return Math.round(value * 100) / 100;
}

// Completion window: the last 30 calendar days ending today, or the days
// since the start date when the learner is newer than 30 days.
export function periodProgress(today: number, startDate: string, logs: PlanLog[]): PeriodProgress {
  const end = localDate(today);
  const earliest = shiftDate(end, -(MONTHLY_CYCLE_DAYS - 1));
  let start = earliest;
  if (isDateString(startDate) && startDate > earliest && startDate <= end) start = startDate;
  const days = localDayDiff(start, end) + 1;
  const stats = buildDayStats(logs);
  let completed = 0;
  let studyDays = 0;
  for (const date of Object.keys(stats)) {
    if (date < start || date > end) continue;
    completed += stats[date].completed;
    if (stats[date].completed > 0) studyDays++;
  }
  const possible = days * 4;
  const rate = possible > 0 ? Math.min(1, completed / possible) : 0;
  return { start, end, days, completed, possible, rate, studyDays };
}

// Weighted score: vocabulary 60% + task completion 20% + self rating 20%
// (self rating converted from a 1-5 scale to 0-100).
// Upgrade when vocabulary >= 80, completion >= 70% and self average >= 3.5.
// Consolidate when vocabulary < 50. Otherwise keep.
export function evaluateMonthly(level: Level, vocabScore: number, completionRate: number,
  selfAvg: number): MonthlyOutcome {
  const completionPct = Math.round(completionRate * 100);
  const selfPct = selfAvg / 5 * 100;
  const totalScore = Math.round(vocabScore * 0.6 + completionPct * 0.2 + selfPct * 0.2);
  if (vocabScore < 50) {
    return {
      totalScore, suggestion: 'consolidate', suggestedLevel: level,
      message: '词汇得分低于 50 分：建议巩固一个月。接下来 30 天每日新词减半，优先复习到期词。'
    };
  }
  const next = nextLevel(level);
  if (vocabScore >= 80 && completionRate >= 0.7 && selfAvg >= 3.5) {
    if (next.length > 0) {
      return {
        totalScore, suggestion: 'upgrade', suggestedLevel: next,
        message: '词汇、任务完成率和自评均达标：建议升到 ' + next + '，切换对应词带与资源池。'
      };
    }
    return {
      totalScore, suggestion: 'keep', suggestedLevel: level,
      message: '已达到最高级别 B2：建议保持当前级别，继续巩固即可。'
    };
  }
  return {
    totalScore, suggestion: 'keep', suggestedLevel: level,
    message: '保持当前级别与学习节奏即可；可结合分项数据查漏补缺。'
  };
}
