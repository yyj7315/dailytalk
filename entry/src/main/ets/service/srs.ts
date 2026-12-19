import type { Level } from './placement.ts';
import { dailyNewWords } from './placement.ts';

export type Grade = 'forgot' | 'fuzzy' | 'known';
export type WordStatus = 'learning' | 'mastered';
export interface WordProgress {
  status: string;
  stage: number;
  ease: number;
  dueAt: number;
  reviewCount: number;
  lapseCount: number;
  firstLearnedAt: number;
}
export interface DailyWord { word: string; rank: number; band: number; }
export interface DailySelection<T extends DailyWord> { due: T[]; fresh: T[]; queue: T[]; }

const INTERVALS = [1, 3, 7, 15, 30, 60];

// All dueAt values are local calendar midnights. Due means dueAt is before
// tomorrow's local midnight. setDate, rather than adding 24h, handles DST.
export function localDayStart(now: number): number {
  const date = new Date(now);
  return new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
}
export function addLocalDays(now: number, days: number): number {
  const date = new Date(localDayStart(now));
  date.setDate(date.getDate() + days);
  return date.getTime();
}
export function isDue(progress: WordProgress, today: number): boolean {
  return progress.dueAt <= localDayStart(today);
}
export function reviewWord(progress: WordProgress | null, grade: Grade, now: number): WordProgress {
  const previous = progress || {
    status: 'new', stage: 0, ease: 2.5, dueAt: 0,
    reviewCount: 0, lapseCount: 0, firstLearnedAt: now
  };
  // A second rating on the same calendar day is ignored after the first
  // rating placed the word in the future. The UI also advances the queue.
  if (progress && !isDue(progress, now)) return progress;
  let stage = previous.stage;
  let ease = previous.ease;
  let lapseCount = previous.lapseCount;
  let days = 1;
  if (grade === 'forgot') {
    stage = Math.max(0, stage - 2);
    ease = Math.max(1.3, Math.round((ease - 0.2) * 100) / 100);
    lapseCount++;
  } else if (grade === 'fuzzy') {
    // +2 is relative to this stage's current scheduled interval, from today.
    days = Math.max(1, Math.round(INTERVALS[Math.min(stage, 5)] * ease)) + 2;
  } else {
    stage++;
    days = Math.max(1, Math.round(INTERVALS[Math.min(stage - 1, 5)] * ease));
  }
  return {
    status: stage >= 5 ? 'mastered' : 'learning', stage, ease,
    dueAt: addLocalDays(now, days), reviewCount: previous.reviewCount + 1,
    lapseCount, firstLearnedAt: previous.firstLearnedAt || now
  };
}

// Main bands: A1 1-2, A2 2-3, B1 3-4, B2 4-5. When exhausted,
// continue toward higher bands, then wrap to lower bands. Rank breaks ties.
export function selectDailyWords<T extends DailyWord>(words: T[],
  progressMap: Record<string, WordProgress>, level: Level, today: number,
  newWordsPerDay: number = dailyNewWords(level)): DailySelection<T> {
  const due = words.filter((word) => {
    const progress = progressMap[word.word];
    return progress !== undefined && isDue(progress, today);
  }).sort((a, b) => progressMap[a.word].dueAt - progressMap[b.word].dueAt || a.rank - b.rank).slice(0, 30);
  const first = level === 'A1' ? 1 : level === 'A2' ? 2 : level === 'B1' ? 3 : 4;
  const bandOrder: number[] = [first, first + 1];
  for (let band = first + 2; band <= 5; band++) bandOrder.push(band);
  for (let band = 1; band < first; band++) bandOrder.push(band);
  const fresh = words.filter((word) => progressMap[word.word] === undefined)
    .sort((a, b) => bandOrder.indexOf(a.band) - bandOrder.indexOf(b.band) || a.rank - b.rank)
    .slice(0, Math.max(0, newWordsPerDay));
  return { due, fresh, queue: due.concat(fresh) };
}
