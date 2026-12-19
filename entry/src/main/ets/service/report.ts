import type { Level } from './placement.ts';
import type { MonthlySelf } from './monthly.ts';
import { selfAverage, evaluateMonthly } from './monthly.ts';

// A monthly report is a serializable snapshot stored in assessments.reportJson
// so the history list never recomputes from later data.
export interface MonthlyReport {
  version: number;
  startedAt: number;
  finishedAt: number;
  levelBefore: string;
  suggestedLevel: string;
  levelAfter: string;
  periodStart: string;
  periodEnd: string;
  periodDays: number;
  vocabCorrect: number;
  vocabTotal: number;
  vocabScore: number;
  completionRate: number;
  completedTasks: number;
  possibleTasks: number;
  selfAvg: number;
  totalScore: number;
  suggestion: string;
  message: string;
  listeningRating: string;
  readingRating: string;
  fluency: number;
  vocabStars: number;
  intelligibility: number;
  listeningChecks: number;
  readingChecks: number;
  studyDays: number;
  totalMinutes: number;
  learned: number;
  mastered: number;
}

export interface MonthlyReportInput {
  startedAt: number;
  finishedAt: number;
  levelBefore: string;
  periodStart: string;
  periodEnd: string;
  periodDays: number;
  vocabCorrect: number;
  vocabTotal: number;
  completedTasks: number;
  possibleTasks: number;
  completionRate: number;
  self: MonthlySelf;
  listeningChecks: number;
  readingChecks: number;
  studyDays: number;
  totalMinutes: number;
  learned: number;
  mastered: number;
}

export const REPORT_DISCLAIMER = '这是学习进度评估，不是官方等级证书。';

export function buildMonthlyReport(input: MonthlyReportInput): MonthlyReport {
  const vocabScore = input.vocabTotal > 0 ? Math.round(input.vocabCorrect * 100 / input.vocabTotal) : 0;
  const selfAvg = selfAverage(input.self);
  const outcome = evaluateMonthly(input.levelBefore as Level, vocabScore, input.completionRate, selfAvg);
  return {
    version: 1,
    startedAt: input.startedAt,
    finishedAt: input.finishedAt,
    levelBefore: input.levelBefore,
    suggestedLevel: outcome.suggestedLevel,
    levelAfter: '',
    periodStart: input.periodStart,
    periodEnd: input.periodEnd,
    periodDays: input.periodDays,
    vocabCorrect: input.vocabCorrect,
    vocabTotal: input.vocabTotal,
    vocabScore,
    completionRate: input.completionRate,
    completedTasks: input.completedTasks,
    possibleTasks: input.possibleTasks,
    selfAvg,
    totalScore: outcome.totalScore,
    suggestion: outcome.suggestion,
    message: outcome.message,
    listeningRating: input.self.listening,
    readingRating: input.self.reading,
    fluency: input.self.fluency,
    vocabStars: input.self.vocabulary,
    intelligibility: input.self.intelligibility,
    listeningChecks: input.listeningChecks,
    readingChecks: input.readingChecks,
    studyDays: input.studyDays,
    totalMinutes: input.totalMinutes,
    learned: input.learned,
    mastered: input.mastered
  };
}

export function suggestionLabel(suggestion: string): string {
  if (suggestion === 'upgrade') return '建议升级';
  if (suggestion === 'consolidate') return '建议巩固';
  return '保持';
}

// Plain-text lines used for the report summary and tests.
export function reportSummary(report: MonthlyReport): string[] {
  return [
    '综合评估 ' + report.totalScore + ' 分 = 词汇 ' + report.vocabScore + ' × 60% + 任务完成率 ' +
      Math.round(report.completionRate * 100) + '% × 20% + 自评均分 ' + report.selfAvg + ' × 20%',
    '评估周期 ' + report.periodStart + ' 至 ' + report.periodEnd + '（' + report.periodDays + ' 天）',
    '学习 ' + report.studyDays + ' 天 · 约 ' + report.totalMinutes + ' 分钟 · 完成 ' +
      report.completedTasks + ' / ' + report.possibleTasks + ' 项任务',
    '累计已学 ' + report.learned + ' 词 · 已掌握 ' + report.mastered + ' 词',
    '词汇卷 ' + report.vocabCorrect + ' / ' + report.vocabTotal + '（' + report.vocabScore + ' 分）',
    '听力自评 ' + report.listeningRating + ' · 阅读自评 ' + report.readingRating +
      ' · 口语自评 流畅度 ' + report.fluency + ' / 词汇 ' + report.vocabStars +
      ' / 可理解度 ' + report.intelligibility,
    '结论：' + report.message,
    '说明：' + REPORT_DISCLAIMER
  ];
}
