// Pure placement rules. No UI, storage, or random state.
export interface PlacementWord {
  word: string;
  translation: string;
  rank: number;
  band: number;
}

export interface QuizQuestion {
  word: string;
  correct: string;
  options: string[];
}

export type Level = 'A1' | 'A2' | 'B1' | 'B2';

export function samplePlacement(words: PlacementWord[]): PlacementWord[] {
  const result: PlacementWord[] = [];
  for (let band = 1; band <= 5; band++) {
    const candidates = words.filter((item) => item.band === band)
      .sort((a, b) => a.rank - b.rank || a.word.localeCompare(b.word));
    if (candidates.length < 12) {
      throw new Error(`Placement band ${band} contains fewer than 12 words`);
    }
    for (let index = 0; index < 12; index++) {
      result.push(candidates[Math.floor((index + 0.5) * candidates.length / 12)]);
    }
  }
  return result;
}

export function estimateVocabulary(sample: PlacementWord[], knownWords: string[], bandSizes: number[]): number {
  let total = 0;
  for (let band = 1; band <= 5; band++) {
    const bandSample = sample.filter((item) => item.band === band);
    if (bandSample.length === 0) continue;
    const known = bandSample.filter((item) => knownWords.includes(item.word)).length;
    total += known * (bandSizes[band - 1] || 0) / bandSample.length;
  }
  return Math.round(total);
}

export function levelFromVocabulary(score: number): Level {
  if (score < 1000) return 'A1';
  if (score <= 2200) return 'A2';
  if (score <= 3600) return 'B1';
  return 'B2';
}

export function makeQuiz(sample: PlacementWord[], knownWords: string[], allWords: PlacementWord[]): QuizQuestion[] {
  const known = sample.filter((item) => knownWords.includes(item.word));
  const selected: PlacementWord[] = [];
  for (let index = 0; index < Math.min(15, known.length); index++) {
    selected.push(known[Math.floor((index + 0.5) * known.length / Math.min(15, known.length))]);
  }
  return selected.map((target, index) => {
    const distractors = allWords.filter((item) => item.band === target.band &&
      item.word !== target.word && item.translation.length > 0 && item.translation !== target.translation)
      .sort((a, b) => a.rank - b.rank || a.word.localeCompare(b.word));
    const unique: string[] = [];
    for (const item of distractors) {
      if (!unique.includes(item.translation)) unique.push(item.translation);
    }
    if (unique.length < 3) throw new Error(`Not enough distractors in band ${target.band}`);
    const offset = (index * 17 + target.rank) % unique.length;
    const options = [target.translation, unique[offset], unique[(offset + 1) % unique.length],
      unique[(offset + 2) % unique.length]];
    const rotation = index % 4;
    return { word: target.word, correct: target.translation,
      options: options.slice(rotation).concat(options.slice(0, rotation)) };
  });
}

export function finalLevel(estimated: Level, correct: number, questionCount: number,
  external: Level | '' = ''): Level {
  if (external) return external;
  if (questionCount === 0 || correct / questionCount >= 0.6) return estimated;
  const levels: Level[] = ['A1', 'A2', 'B1', 'B2'];
  return levels[Math.max(0, levels.indexOf(estimated) - 1)];
}

export function dailyNewWords(level: Level): number {
  if (level === 'A1') return 6;
  if (level === 'A2') return 8;
  if (level === 'B1') return 10;
  return 12;
}
