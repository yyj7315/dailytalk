import { common } from '@kit.AbilityKit';
import { connection } from '@kit.NetworkKit';
import { AssessmentRecord, DailyRepository, PlacementReport, ResourceRecord, WordRecord } from '../data/DailyRepository';
import { Level, PlacementWord, QuizQuestion, samplePlacement, estimateVocabulary,
  levelFromVocabulary, makeQuiz, finalLevel, dailyNewWords } from '../service/placement';
import { WordProgress, Grade } from '../service/srs';
import { PlanTask, PlanResource, PlanLog, buildTodayPlan, localDate, selectPrimaryResource } from '../service/plan';
import { StudyStats, HeatCell, buildStudyStats, buildMonthHeatmap, chunkWeeks } from '../service/stats';
import { MonthlyQuestion, MonthlySelf, buildMonthlyQuestions, cycleDueFromStart,
  effectiveNewWords, isMonthlyDue, periodProgress, selectMonthlyTargets } from '../service/monthly';
import { MonthlyReport, MonthlyReportInput, REPORT_DISCLAIMER, buildMonthlyReport,
  suggestionLabel } from '../service/report';
import { AudioService, TtsInitState } from '../service/AudioService';
import { validateCustomResource, parseSharedResource, SharedParse } from '../service/custom';
import { subscribeSharedText, SharedEvent } from '../service/shareBus';

const VOICE_DOWNLOADING_TIP = '正在下载英语语音包，完成后可发音…';
const OFFLINE_LINK_TIP = '当前无网络，打开外部学习资源需先联网（词卡、复习、统计与录音可离线使用）';

@Entry
@Component
struct Index {
  private repo: DailyRepository = new DailyRepository();
  @State phase: string = 'loading';
  @State errorText: string = '';
  @State loadedCount: number = 0;
  @State selectedTab: number = 0;
  @State dailyMinutes: number = 25;
  @State currentLevel: string = '';
  @State sample: PlacementWord[] = [];
  @State knownWords: string[] = [];
  @State recognitionIndex: number = 0;
  @State quiz: QuizQuestion[] = [];
  @State questionIndex: number = 0;
  @State quizCorrect: number = 0;
  @State vocabScore: number = 0;
  @State estimatedLevel: Level = 'A1';
  @State chosenExternal: string = '';
  @State startedAt: number = 0;
  @State resources: ResourceRecord[] = [];
  @State todayTasks: PlanTask[] = [];
  @State todayQueue: WordRecord[] = [];
  @State dueCount: number = 0;
  @State freshCount: number = 0;
  @State todayLearned: number = 0;
  @State vocabDone: boolean = false;
  @State completedCount: number = 0;
  @State streak: number = 0;
  @State session: WordRecord[] = [];
  @State sessionIndex: number = 0;
  @State meaningShown: boolean = false;
  @State knownCount: number = 0;
  @State fuzzyCount: number = 0;
  @State forgotCount: number = 0;
  @State sessionFresh: number = 0;
  @State ttsReady: boolean = false;
  @State task: PlanTask = { skill: '', title: '', minutes: 0, resource: null,
    alternatives: [], completed: false, ratingValue: '' };
  @State chosenResourceId: string = '';
  @State rating: string = '';
  @State unknownCount: number = 0;
  @State fluency: number = 3;
  @State intelligibility: number = 3;
  @State isRecording: boolean = false;
  @State hasRecording: boolean = false;
  @State micDenied: boolean = false;
  @State audioMessage: string = '';
  @State linkMessage: string = '';
  @State skillFilter: string = 'all';
  @State levelFilter: string = 'all';
  @State resourceSearch: string = '';
  @State bookmarks: string[] = [];
  @State addOpen: boolean = false;
  @State addTitle: string = '';
  @State addUrl: string = '';
  @State addMessage: string = '';
  @State resourceMessage: string = '';
  @State hiddenCount: number = 0;
  @State formKind: string = 'add';
  @State formTargetId: string = '';
  @State pendingDeleteId: string = '';
  @State shareTitle: string = '';
  @State shareUrl: string = '';
  @State shareSkill: string = 'listening';
  @State shareMessage: string = '';
  @State shareSaved: boolean = false;
  private shareReturnPhase: string = 'welcome';
  private pendingShareText: string = '';
  private shareSubscribed: boolean = false;
  @State viewYear: number = 2026;
  @State viewMonth: number = 1;
  @State monthTitle: string = '';
  @State heatCells: HeatCell[] = [];
  @State statStreak: number = 0;
  @State statLongest: number = 0;
  @State statStudyDays: number = 0;
  @State statMinutes: number = 0;
  @State statLearned: number = 0;
  @State statMastered: number = 0;
  @State statLearning: number = 0;
  @State statDue: number = 0;
  @State skillVocab: number = 0;
  @State skillListening: number = 0;
  @State skillSpeaking: number = 0;
  @State skillReading: number = 0;
  @State assessments: AssessmentRecord[] = [];
  @State monthlyReports: MonthlyReport[] = [];
  @State monthlyDueAt: number = 0;
  @State monthlyDue: boolean = false;
  @State reviewBoostActive: boolean = false;
  @State reviewBoostUntil: number = 0;
  @State mQuestions: MonthlyQuestion[] = [];
  @State mIndex: number = 0;
  @State mCorrect: number = 0;
  @State mStartedAt: number = 0;
  @State mListeningRating: string = '';
  @State mReadingRating: string = '';
  @State mListenChecks: boolean[] = [false, false, false];
  @State mReadChecks: boolean[] = [false, false, false];
  @State mFluency: number = 3;
  @State mVocabStars: number = 3;
  @State mIntelligibility: number = 3;
  @State mReport: MonthlyReport | null = null;
  @State mHistory: boolean = false;
  @State mMessage: string = '';
  @State confirmClear: boolean = false;
  private progressMap: Record<string, WordProgress> = {};
  private allLogs: PlanLog[] = [];
  @State recordingBusy: boolean = false;
  private pageVisible: boolean = true;
  private audio: AudioService = new AudioService();
  private tabs: string[] = ['今日', '资源', '进度', '我的'];

  aboutToAppear(): void {
    this.load();
    if (!this.shareSubscribed) {
      this.shareSubscribed = true;
      subscribeSharedText((event: SharedEvent) => { this.onSharedText(event.text); });
    }
  }
  onPageShow(): void {
    this.pageVisible = true;
    // Coming back from background (or another app) may cross midnight or a
    // monthly due date; refresh the today card and progress tab in place.
    if (this.phase === 'home' && this.repo.getSettings().level) {
      this.refreshToday();
      if (this.selectedTab === 2) this.loadProgressTab();
    }
  }
  onPageHide(): void {
    this.pageVisible = false;
    this.audio.cancelPendingStart();
    if (this.isRecording) this.audio.stop().then(() => {
      this.isRecording = false; this.hasRecording = true;
    }).catch((error: Error) => { console.error('Stop background recording failed: ' + String(error)); });
  }

  private async load(): Promise<void> {
    try {
      await this.repo.initialize(getContext(this) as common.UIAbilityContext,
        (count: number) => { this.loadedCount = count; });
      const settings = this.repo.getSettings();
      this.dailyMinutes = settings.dailyMinutes;
      this.currentLevel = settings.level;
      this.resources = this.repo.getResources();
      this.hiddenCount = this.repo.getHiddenResourceCount();
      const today = new Date();
      this.viewYear = today.getFullYear();
      this.viewMonth = today.getMonth() + 1;
      if (settings.level) await this.refreshToday();
      this.phase = settings.level ? 'home' : 'welcome';
      if (this.pendingShareText) {
        const text = this.pendingShareText;
        this.pendingShareText = '';
        this.openSharePanel(text);
      }
    } catch (error) {
      this.errorText = String(error);
      this.phase = 'error';
      console.error('DailyTalk startup failed: ' + String(error));
    }
  }

  private beginPlacement(): void {
    this.startedAt = Date.now();
    this.sample = samplePlacement(this.repo.getWords());
    this.knownWords = [];
    this.recognitionIndex = 0;
    this.quiz = [];
    this.questionIndex = 0;
    this.quizCorrect = 0;
    this.chosenExternal = '';
    this.phase = 'recognition';
  }

  private recognize(known: boolean): void {
    const word = this.sample[this.recognitionIndex];
    if (known) this.knownWords = this.knownWords.concat([word.word]);
    if (this.recognitionIndex < 59) {
      this.recognitionIndex++;
      return;
    }
    this.vocabScore = estimateVocabulary(this.sample, this.knownWords,
      [1000, 1000, 1000, 1000, 1000]);
    this.estimatedLevel = levelFromVocabulary(this.vocabScore);
    this.quiz = makeQuiz(this.sample, this.knownWords, this.repo.getWords());
    this.phase = this.quiz.length ? 'quiz' : 'result';
  }

  private answer(option: string): void {
    if (option === this.quiz[this.questionIndex].correct) this.quizCorrect++;
    if (this.questionIndex + 1 < this.quiz.length) this.questionIndex++;
    else this.phase = 'result';
  }

  private resultLevel(): Level {
    return finalLevel(this.estimatedLevel, this.quizCorrect, this.quiz.length,
      this.chosenExternal as Level | '');
  }

  private async saveResult(): Promise<void> {
    try {
      const report: PlacementReport = {
        startedAt: this.startedAt, levelBefore: this.currentLevel,
        levelSuggested: finalLevel(this.estimatedLevel, this.quizCorrect, this.quiz.length),
        vocabScore: this.vocabScore, quizCorrect: this.quizCorrect,
        quizCount: this.quiz.length, externalLevel: this.chosenExternal,
        knownWords: this.knownWords.length
      };
      const level = this.resultLevel();
      await this.repo.savePlacement(report, level);
      this.currentLevel = level;
      await this.refreshToday();
      this.selectedTab = 0;
      this.phase = 'home';
    } catch (error) {
      this.errorText = String(error);
      this.phase = 'error';
    }
  }

  private hasNetwork(): boolean {
    try {
      return connection.hasDefaultNetSync();
    } catch (error) {
      console.error('Check network failed: ' + String(error));
      return true;
    }
  }

  private async openUrl(url: string): Promise<boolean> {
    if (!this.hasNetwork()) {
      this.linkMessage = OFFLINE_LINK_TIP;
      return false;
    }
    try {
      await (getContext(this) as common.UIAbilityContext).openLink(url,
        { appLinkingOnly: false });
      return true;
    } catch (error) { console.error('Open link failed: ' + String(error)); return false; }
  }

  private openPlacement(id: string): void {
    const links = this.resources.filter((item) => item.id === id &&
      item.reachability === 'reachable');
    if (links.length) this.openUrl(links[0].url);
  }

  private async refreshToday(): Promise<void> {
    this.progressMap = await this.repo.getProgress();
    this.allLogs = await this.repo.getLogs();
    this.bookmarks = await this.repo.getBookmarks();
    const settings = this.repo.getSettings();
    const now = Date.now();
    const date = localDate(now);
    const learnedNewToday = Object.keys(this.progressMap).filter((word: string) =>
      localDate(this.progressMap[word].firstLearnedAt) === date).length;
    const baseNew = settings.newWordsPerDay || dailyNewWords(settings.level as Level);
    const boostUntil = settings.reviewBoostUntil || 0;
    const remainingNew = Math.max(0,
      effectiveNewWords(baseNew, boostUntil, now) - learnedNewToday);
    const dueAt = settings.nextMonthlyTestAt || cycleDueFromStart(settings.startDate);
    this.monthlyDueAt = dueAt;
    this.monthlyDue = isMonthlyDue(dueAt, now);
    this.reviewBoostUntil = boostUntil;
    this.reviewBoostActive = boostUntil > 0 && now < boostUntil;
    const plan = buildTodayPlan(now, settings.level as Level, settings.dailyMinutes,
      this.repo.getWords(), this.progressMap, this.allLogs, this.resources as PlanResource[],
      remainingNew);
    this.todayTasks = plan.tasks;
    this.todayQueue = plan.vocab.queue as WordRecord[];
    this.dueCount = plan.vocab.due.length;
    this.freshCount = plan.vocab.fresh.length;
    this.todayLearned = plan.vocab.learned;
    this.vocabDone = plan.vocab.completed;
    this.completedCount = plan.completedCount;
    this.refreshStats();
  }

  private refreshStats(): void {
    const now = Date.now();
    const stats: StudyStats = buildStudyStats(now, this.allLogs, this.progressMap);
    this.streak = stats.streak;
    this.statStreak = stats.streak;
    this.statLongest = stats.longestStreak;
    this.statStudyDays = stats.studyDays;
    this.statMinutes = stats.totalMinutes;
    this.statLearned = stats.learned;
    this.statMastered = stats.mastered;
    this.statLearning = stats.learning;
    this.statDue = stats.due;
    this.skillVocab = stats.skillDays.vocab;
    this.skillListening = stats.skillDays.listening;
    this.skillSpeaking = stats.skillDays.speaking;
    this.skillReading = stats.skillDays.reading;
    this.heatCells = buildMonthHeatmap(this.viewYear, this.viewMonth, now, stats.days);
    this.monthTitle = this.viewYear + ' 年 ' + this.viewMonth + ' 月';
  }

  private async loadProgressTab(): Promise<void> {
    try {
      this.progressMap = await this.repo.getProgress();
      this.allLogs = await this.repo.getLogs();
      this.assessments = await this.repo.getAssessments();
      this.monthlyReports = await this.repo.getMonthlyReports();
      this.refreshStats();
    } catch (error) {
      console.error('Load progress tab failed: ' + String(error));
    }
  }

  private changeMonth(delta: number): void {
    let year = this.viewYear;
    let month = this.viewMonth + delta;
    if (month < 1) {
      month = 12;
      year--;
    } else if (month > 12) {
      month = 1;
      year++;
    }
    this.viewYear = year;
    this.viewMonth = month;
    this.refreshStats();
  }

  private canGoNextMonth(): boolean {
    const now = new Date();
    return this.viewYear < now.getFullYear() ||
      (this.viewYear === now.getFullYear() && this.viewMonth < now.getMonth() + 1);
  }

  private weeks(): HeatCell[][] {
    return chunkWeeks(this.heatCells);
  }

  private heatColor(level: number): string {
    if (level >= 4) return '#176381';
    if (level === 3) return '#4E9FB6';
    if (level === 2) return '#93C8D8';
    if (level === 1) return '#CDE5EC';
    return '#EEF3F6';
  }

  private heatTextColor(level: number): string {
    return level >= 3 ? '#FFFFFF' : '#18364A';
  }

  private assessmentLabel(item: AssessmentRecord): string {
    const date = localDate(item.finishedAt);
    if (item.type === 'monthly') {
      let label = date + ' · 月度小测 · 综合 ' + item.totalScore + ' 分 · ' + suggestionLabel(item.suggestion);
      if (item.levelAfter) label += ' → 已升 ' + item.levelAfter;
      else if (item.suggestion === 'upgrade') label += '（建议 ' + item.levelSuggested + '）';
      return label;
    }
    const finalLevel = item.externalLevel ? item.externalLevel : item.levelSuggested;
    if (item.externalLevel && item.externalLevel !== item.levelSuggested) {
      return date + ' · 定级评估 · 结果 ' + finalLevel + '（估测建议 ' + item.levelSuggested + '）';
    }
    return date + ' · 定级评估 · 结果 ' + finalLevel;
  }

  private monthlyDueText(): string {
    if (this.monthlyDueAt <= 0) return '完成定级后每 30 天一次月度小测';
    if (this.monthlyDue) return '月度小测已到期（每 30 天一次）';
    return '下次月度小测：' + localDate(this.monthlyDueAt);
  }

  private startTts(): void {
    this.audio.initTts(() => {
      this.ttsReady = false; this.audioMessage = '本机英语离线语音不可用';
    }, (state: TtsInitState) => {
      if (state === 'downloading') this.audioMessage = VOICE_DOWNLOADING_TIP;
      else if (state === 'ready' && this.audioMessage === VOICE_DOWNLOADING_TIP) this.audioMessage = '';
    }).then((ready: boolean) => {
      this.ttsReady = ready;
      if (!ready && this.audioMessage !== VOICE_DOWNLOADING_TIP) this.audioMessage = '本机英语离线语音不可用';
    });
  }

  private async beginMonthly(): Promise<void> {
    try {
      this.progressMap = await this.repo.getProgress();
      this.allLogs = await this.repo.getLogs();
      const settings = this.repo.getSettings();
      const words = this.repo.getWords();
      const targets = selectMonthlyTargets(words, this.progressMap,
        settings.level as Level, Date.now(), 20, 12);
      this.mQuestions = buildMonthlyQuestions(targets, words);
      this.mIndex = 0;
      this.mCorrect = 0;
      this.mStartedAt = Date.now();
      this.mListeningRating = '';
      this.mReadingRating = '';
      this.mListenChecks = [false, false, false];
      this.mReadChecks = [false, false, false];
      this.mFluency = 3;
      this.mVocabStars = 3;
      this.mIntelligibility = 3;
      this.mReport = null;
      this.mHistory = false;
      this.mMessage = '';
      this.isRecording = false;
      this.hasRecording = false;
      this.micDenied = false;
      this.audioMessage = '';
      this.phase = 'monthlyVocab';
    } catch (error) {
      this.mMessage = '准备月度小测失败：' + String(error);
      console.error('Begin monthly failed: ' + String(error));
    }
  }

  private answerMonthly(option: string): void {
    if (option === this.mQuestions[this.mIndex].correct) this.mCorrect++;
    if (this.mIndex + 1 < this.mQuestions.length) {
      this.mIndex++;
      return;
    }
    this.audioMessage = '';
    this.phase = 'monthlyTasks';
    this.startTts();
  }

  private toggleCheck(listening: boolean, index: number): void {
    if (listening) {
      const next = this.mListenChecks.slice();
      next[index] = !next[index];
      this.mListenChecks = next;
    } else {
      const next = this.mReadChecks.slice();
      next[index] = !next[index];
      this.mReadChecks = next;
    }
  }

  private monthlyResource(skill: string): ResourceRecord | null {
    const level = this.repo.getSettings().level;
    return selectPrimaryResource(this.resources, this.allLogs, skill, level);
  }

  private monthlySpeechTitle(): string {
    const titles: string[] = this.currentLevel === 'A1' ?
      ['用 3 句话介绍你自己', '用 3 句话说说你的房间', '用 3 句话说说你的一天'] :
      this.currentLevel === 'A2' ?
        ['用 4 句话说说你最近一次购物', '用 4 句话介绍你常去的一家店', '用 4 句话说说上周末'] :
        this.currentLevel === 'B1' ?
          ['用 5 句话说说最近一次出行', '用 5 句话说说你如何解决一个小问题', '用 5 句话说说你的工作或学习'] :
          ['用 5–6 句话谈谈你对一个日常话题的看法', '用 5–6 句话描述一次印象深刻的对话', '用 5–6 句话说明你的一个长期计划'];
    return titles[new Date().getDate() % 3];
  }

  private monthlySpeechSentences(): string[] {
    if (this.currentLevel === 'A1') {
      return ['I live in a small city.', 'I get up at seven every day.', 'I like to read English in the evening.'];
    }
    if (this.currentLevel === 'A2') {
      return ['Last weekend I went shopping with my friend.', 'The shop was not very big, but it had many things.',
        'I bought a jacket and we had lunch together.'];
    }
    if (this.currentLevel === 'B1') {
      return ['Last month I took a short trip to a nearby town.', 'The train was crowded, so I left early in the morning.',
        'I enjoyed the trip and would like to go again.'];
    }
    return ['I have been thinking about this question for a long time.', 'In my view, the most important thing is to listen first.',
      'That is why I want to share my own experience with you.'];
  }

  private async submitMonthly(): Promise<void> {
    try {
      this.audio.cancelPendingStart();
      if (this.isRecording) { await this.audio.stop(); this.isRecording = false; this.hasRecording = true; }
      await this.audio.deleteRecording();
      this.hasRecording = false;
      this.progressMap = await this.repo.getProgress();
      this.allLogs = await this.repo.getLogs();
      const settings = this.repo.getSettings();
      const now = Date.now();
      const stats = buildStudyStats(now, this.allLogs, this.progressMap);
      const period = periodProgress(now, settings.startDate, this.allLogs);
      const self: MonthlySelf = { listening: this.mListeningRating, reading: this.mReadingRating,
        fluency: this.mFluency, vocabulary: this.mVocabStars, intelligibility: this.mIntelligibility };
      const input: MonthlyReportInput = {
        startedAt: this.mStartedAt, finishedAt: now, levelBefore: settings.level,
        periodStart: period.start, periodEnd: period.end, periodDays: period.days,
        vocabCorrect: this.mCorrect, vocabTotal: this.mQuestions.length,
        completedTasks: period.completed, possibleTasks: period.possible,
        completionRate: period.rate, self,
        listeningChecks: this.mListenChecks.filter((value: boolean) => value).length,
        readingChecks: this.mReadChecks.filter((value: boolean) => value).length,
        studyDays: period.studyDays, totalMinutes: stats.totalMinutes,
        learned: stats.learned, mastered: stats.mastered
      };
      const report = buildMonthlyReport(input);
      await this.repo.saveMonthlyReport(report);
      this.mReport = report;
      this.mHistory = false;
      this.mMessage = '';
      this.phase = 'monthlyReport';
      await this.refreshToday();
    } catch (error) {
      this.mMessage = '生成月度报告失败：' + String(error);
    }
  }

  private async acceptUpgrade(): Promise<void> {
    const report = this.mReport;
    if (!report) return;
    try {
      await this.repo.applyMonthlyUpgrade(report.finishedAt, report.suggestedLevel as Level);
      this.currentLevel = report.suggestedLevel;
      await this.refreshToday();
      await this.loadProgressTab();
      const matched = this.monthlyReports.find((item) => item.finishedAt === report.finishedAt);
      if (matched) this.mReport = matched;
      this.mHistory = true;
      this.mMessage = '已切换到 ' + report.suggestedLevel + '：词带与资源池已更新。';
    } catch (error) {
      this.mMessage = '升级失败：' + String(error);
    }
  }

  private declineUpgrade(): void {
    const before = this.mReport ? this.mReport.levelBefore : this.currentLevel;
    this.mHistory = true;
    this.mMessage = '已保持 ' + before + '，可继续按当前节奏学习。';
  }

  private openMonthlyHistory(item: MonthlyReport): void {
    this.mReport = item;
    this.mHistory = true;
    this.mMessage = '';
    this.phase = 'monthlyReport';
  }

  private async changeDailyMinutes(minutes: number): Promise<void> {
    try {
      this.dailyMinutes = minutes;
      await this.repo.saveDailyMinutes(minutes);
      if (this.repo.getSettings().level) await this.refreshToday();
    } catch (error) {
      this.mMessage = '保存每日时长失败：' + String(error);
    }
  }

  private async clearAllData(): Promise<void> {
    try {
      this.audio.cancelPendingStart();
      if (this.isRecording) { await this.audio.stop(); this.isRecording = false; }
      await this.audio.deleteRecording();
      await this.repo.clearAllData();
      this.reloadResources();
      this.addOpen = false; this.addTitle = ''; this.addUrl = ''; this.addMessage = '';
      this.resourceMessage = ''; this.hiddenCount = 0; this.formKind = 'add'; this.formTargetId = '';
      this.pendingDeleteId = '';
      this.currentLevel = '';
      this.dailyMinutes = 25;
      this.todayTasks = [];
      this.todayQueue = [];
      this.allLogs = [];
      this.progressMap = {};
      this.bookmarks = [];
      this.assessments = [];
      this.monthlyReports = [];
      this.mReport = null;
      this.mHistory = false;
      this.mMessage = '';
      this.confirmClear = false;
      this.hasRecording = false;
      this.isRecording = false;
      this.monthlyDueAt = 0;
      this.monthlyDue = false;
      this.reviewBoostActive = false;
      this.reviewBoostUntil = 0;
      this.completedCount = 0;
      this.streak = 0;
      this.statStreak = 0;
      this.statLongest = 0;
      this.statStudyDays = 0;
      this.statMinutes = 0;
      this.statLearned = 0;
      this.statMastered = 0;
      this.statLearning = 0;
      this.statDue = 0;
      this.skillVocab = 0;
      this.skillListening = 0;
      this.skillSpeaking = 0;
      this.skillReading = 0;
      this.selectedTab = 0;
      this.phase = 'welcome';
    } catch (error) {
      this.mMessage = '清空数据失败：' + String(error);
      this.confirmClear = false;
      this.phase = 'home';
    }
  }

  private async beginSession(): Promise<void> {
    this.session = this.todayQueue;
    this.sessionFresh = this.freshCount;
    this.sessionIndex = 0;
    this.meaningShown = false;
    this.knownCount = 0; this.fuzzyCount = 0; this.forgotCount = 0;
    this.phase = this.session.length ? 'wordSession' : 'wordEnd';
    this.ttsReady = await this.audio.initTts(() => {
      this.ttsReady = false; this.audioMessage = '本机英语离线语音不可用';
    }, (state: TtsInitState) => {
      if (state === 'downloading') this.audioMessage = VOICE_DOWNLOADING_TIP;
      else if (state === 'ready' && this.audioMessage === VOICE_DOWNLOADING_TIP) this.audioMessage = '';
    });
    if (!this.ttsReady && this.audioMessage !== VOICE_DOWNLOADING_TIP) this.audioMessage = '本机英语离线语音不可用';
  }
  private async gradeSession(grade: Grade): Promise<void> {
    try {
      const word = this.session[this.sessionIndex];
      this.progressMap[word.word] = await this.repo.review(word, grade,
        this.progressMap[word.word] || null, Date.now());
      if (grade === 'known') this.knownCount++;
      else if (grade === 'fuzzy') this.fuzzyCount++;
      else this.forgotCount++;
      if (this.sessionIndex + 1 < this.session.length) {
        this.sessionIndex++; this.meaningShown = false;
      } else {
        await this.repo.log('vocab_done', '', '', Math.max(3, Math.round(this.dailyMinutes * 0.3)),
          'summary', JSON.stringify({ known: this.knownCount, fuzzy: this.fuzzyCount,
            forgot: this.forgotCount }), '', Date.now());
        await this.refreshToday(); this.phase = 'wordEnd';
      }
    } catch (error) { this.audioMessage = '保存词卡失败：' + String(error); }
  }
  private openTask(task: PlanTask): void {
    this.task = task; this.chosenResourceId = task.resource ? task.resource.id : '';
    this.rating = ''; this.unknownCount = 0; this.fluency = 3; this.intelligibility = 3;
    this.audioMessage = ''; this.linkMessage = '';
    this.closeResourceForm();
    this.resourceMessage = ''; this.pendingDeleteId = '';
    this.phase = 'taskDetail';
    if (task.skill === 'speaking') this.audio.initTts(() => {
      this.ttsReady = false; this.audioMessage = '本机英语离线语音不可用';
    }, (state: TtsInitState) => {
      if (state === 'downloading') this.audioMessage = VOICE_DOWNLOADING_TIP;
      else if (state === 'ready' && this.audioMessage === VOICE_DOWNLOADING_TIP) this.audioMessage = '';
    }).then((ready: boolean) => {
      this.ttsReady = ready;
      if (!ready) this.audioMessage = '本机英语离线语音不可用';
    });
  }
  private chosenResource(): ResourceRecord | null {
    return this.resources.find((item) => item.id === this.chosenResourceId) || null;
  }
  private async openLearningLink(url: string): Promise<void> {
    if (!this.hasNetwork()) {
      this.linkMessage = OFFLINE_LINK_TIP;
      return;
    }
    this.audio.cancelPendingStart();
    if (this.isRecording) {
      await this.audio.stop(); this.isRecording = false; this.hasRecording = true;
    }
    const opened = await this.openUrl(url);
    if (opened) this.linkMessage = '已跳转，学完回来打卡';
    else if (this.hasNetwork()) this.linkMessage = '打开失败，请尝试备选资源';
  }
  private async submitTask(): Promise<void> {
    try {
      this.audio.cancelPendingStart();
      let value = this.rating;
      let note = '';
      if (this.task.skill === 'reading') note = '生词数：' + this.unknownCount;
      if (this.task.skill === 'speaking') value = JSON.stringify({ fluency: this.fluency,
        intelligibility: this.intelligibility });
      await this.repo.log(this.task.skill, this.chosenResourceId, '', this.task.minutes,
        this.task.skill === 'speaking' ? 'selfStars' : 'self', value, note);
      if (this.isRecording) { await this.audio.stop(); this.isRecording = false; this.hasRecording = true; }
      await this.audio.deleteRecording(); this.hasRecording = false;
      await this.refreshToday(); this.phase = 'home'; this.selectedTab = 0;
    } catch (error) { this.audioMessage = '保存打卡失败：' + String(error); }
  }
  private async recordAction(): Promise<void> {
    if (this.recordingBusy) return;
    this.recordingBusy = true;
    try {
      if (this.isRecording) {
        await this.audio.stop(); this.isRecording = false; this.hasRecording = true;
        this.audioMessage = '录音已保存在本机，可回放或重录';
      } else {
        if (this.micDenied) { this.audioMessage = '麦克风未授权，可跳过录音直接自评'; return; }
        const startPhase = this.phase;
        const allowed = await this.audio.requestMicrophone(getContext(this) as common.UIAbilityContext);
        if (!allowed) { this.micDenied = true; this.audioMessage = '麦克风未授权，可跳过录音直接自评'; return; }
        if (!this.pageVisible || this.phase !== startPhase) {
          this.isRecording = false;
          return;
        }
        const startedPath = await this.audio.start(getContext(this) as common.UIAbilityContext);
        if (!startedPath || !this.pageVisible || this.phase !== startPhase) {
          if (startedPath) {
            await this.audio.stop();
            await this.audio.deleteRecording();
          }
          this.isRecording = false;
          return;
        }
        this.isRecording = true; this.hasRecording = false; this.audioMessage = '正在录音';
      }
    } catch (error) { this.isRecording = false; this.audioMessage = '录音失败：' + String(error); }
    finally { this.recordingBusy = false; }
  }
  private filteredResources(): ResourceRecord[] {
    const query = this.resourceSearch.toLowerCase();
    return this.resources.filter((item) =>
      (this.skillFilter === 'all' || item.skill === this.skillFilter) &&
      (this.levelFilter === 'all' || item.levels.includes(this.levelFilter)) &&
      (!query || item.title.toLowerCase().includes(query) || item.provider.toLowerCase().includes(query)));
  }
  private reachLabel(value: string): string {
    if (value === 'reachable') return '可正常打开';
    if (value === 'blocked') return '当前网络打不开';
    if (value === 'challenge') return '可能需人机验证';
    if (value === 'custom') return '仅本机';
    return '国内网络待实测';
  }
  private ratingText(value: string): string {
    if (value.indexOf('{') === 0) {
      try {
        const stars = JSON.parse(value) as Record<string, number>;
        return '流利 ' + String(stars['fluency'] ? stars['fluency'] : 0) + '/5 · 清晰 ' +
          String(stars['intelligibility'] ? stars['intelligibility'] : 0) + '/5';
      } catch (error) {
        return value;
      }
    }
    return value;
  }
  private roleLabel(value: string): string {
    return value === 'primary' ? '主链接' : value === 'backup' ? '备选' : value === 'custom' ? '我的添加' : '工具';
  }
  private skillLabel(value: string): string {
    if (value === 'listening') return '听力';
    if (value === 'reading') return '阅读';
    if (value === 'speaking') return '口语';
    if (value === 'dictionary') return '查词';
    if (value === 'placement') return '定级';
    return '学习';
  }
  private reloadResources(): void {
    this.resources = this.repo.getResources().slice();
    this.hiddenCount = this.repo.getHiddenResourceCount();
  }
  private syncCurrentTask(): void {
    const updated = this.todayTasks.find((item) => item.skill === this.task.skill);
    if (updated) this.task = updated;
  }
  private chosenIsListed(): boolean {
    return this.task.alternatives.some((item: PlanResource) => item.id === this.chosenResourceId);
  }
  private alternativeLabel(item: PlanResource): string {
    if (item.custom === true) return item.title + ' · 我的添加';
    if (item.replaced === true) return item.title + ' · 我的替换';
    return item.title + ' · ' + this.roleLabel(item.role) + ' · ' + this.reachLabel(item.reachability);
  }
  private libraryLabel(item: ResourceRecord): string {
    if (item.custom) return '我的添加 · 仅本机 · ' + this.skillLabel(item.skill);
    if (item.replaced === true) return '我的替换 · 仅本机 · ' + this.skillLabel(item.skill);
    return item.provider + ' · ' + item.levels.join('/') + ' · ' +
      this.roleLabel(item.role) + ' · ' + this.reachLabel(item.reachability);
  }
  private formTitle(): string {
    if (this.formKind === 'builtin') return '替换为我的链接';
    if (this.formKind === 'custom') return '替换我的资源';
    return '添加我的资源';
  }
  private formHint(): string {
    if (this.formKind === 'builtin') {
      return '保存后会替换这条内置资源的名称和链接，技能、级别与学习步骤保持不变；仅保存在本机，可随时恢复默认。';
    }
    if (this.formKind === 'custom') return '保存后会更新这条我的资源的名称和链接；仅保存在本机。';
    return '保存后会出现在同技能任务的同级备选里，仅保存在本机，不上传、不验证网页内容。';
  }
  private formTargetReplaced(): boolean {
    if (this.formKind !== 'builtin') return false;
    const item = this.resources.find((entry) => entry.id === this.formTargetId);
    return item !== undefined && item.replaced === true;
  }
  private closeResourceForm(): void {
    this.addOpen = false; this.addTitle = ''; this.addUrl = ''; this.addMessage = '';
    this.formKind = 'add'; this.formTargetId = '';
  }
  private openAddForm(): void {
    this.closeResourceForm();
    this.pendingDeleteId = '';
    this.addOpen = true;
  }
  private startReplace(item: PlanResource, inline: boolean): void {
    const full = this.resources.find((entry) => entry.id === item.id);
    this.formKind = item.custom === true ? 'custom' : 'builtin';
    this.formTargetId = item.id;
    this.addTitle = item.title;
    this.addUrl = full ? full.url : item.url;
    this.addMessage = ''; this.resourceMessage = ''; this.pendingDeleteId = '';
    if (inline) this.addOpen = true;
    else this.phase = 'resourceEdit';
  }
  private replaceChosen(): void {
    const item = this.chosenResource();
    if (item) this.startReplace(item, true);
  }
  private async saveResourceForm(fromLibrary: boolean): Promise<void> {
    const checked = validateCustomResource(this.addTitle, this.addUrl);
    if (!checked.ok) { this.addMessage = checked.message; return; }
    try {
      if (this.formKind === 'builtin') {
        await this.repo.replaceBuiltinResource(this.formTargetId, checked.title, checked.url);
      } else if (this.formKind === 'custom') {
        await this.repo.updateCustomResource(this.formTargetId, checked.title, checked.url);
      } else {
        await this.repo.addCustomResource(checked.title, checked.url, this.task.skill);
      }
      this.reloadResources();
      if (this.repo.getSettings().level) await this.refreshToday();
      this.syncCurrentTask();
      if (this.chosenResource()) {
        // Keep the current selection; if it vanished, syncCurrentTask already reset it.
      } else {
        this.chosenResourceId = this.task.resource ? this.task.resource.id : '';
      }
      if (fromLibrary) {
        this.resourceMessage = this.formKind === 'builtin' ? '已替换内置资源，仅本机保存' :
          this.formKind === 'custom' ? '已更新我的资源' : '已保存我的资源';
        this.closeResourceForm();
        this.phase = 'home';
        this.selectedTab = 1;
        return;
      }
      const becamePrimary = this.task.resource !== null && this.task.resource.id === this.chosenResourceId &&
        this.task.resource.custom === true;
      this.resourceMessage = this.formKind === 'builtin' ? '已替换，点击上方按钮打开新链接' :
        this.formKind === 'custom' ? '已更新我的资源' :
          (becamePrimary ? '已添加为当前主资源，点击上方按钮打开' : '已添加到同级备选，点击上方条目即可切换');
      this.closeResourceForm();
      this.linkMessage = '';
    } catch (error) {
      this.addMessage = '保存失败：' + String(error);
    }
  }
  private async restoreFormDefault(fromLibrary: boolean): Promise<void> {
    try {
      await this.repo.restoreBuiltinResource(this.formTargetId);
      this.reloadResources();
      if (this.repo.getSettings().level) await this.refreshToday();
      this.syncCurrentTask();
      this.resourceMessage = '已恢复默认内置资源';
      this.closeResourceForm();
      this.pendingDeleteId = '';
      if (fromLibrary) {
        this.phase = 'home';
        this.selectedTab = 1;
      }
    } catch (error) {
      this.addMessage = '恢复失败：' + String(error);
    }
  }
  private async deleteResource(id: string): Promise<void> {
    if (this.pendingDeleteId !== id) {
      this.pendingDeleteId = id;
      return;
    }
    const target = this.resources.find((item) => item.id === id);
    if (!target) { this.pendingDeleteId = ''; return; }
    try {
      if (target.custom) await this.repo.deleteCustomResource(id);
      else await this.repo.deleteBuiltinResource(id);
      this.reloadResources();
      if (this.repo.getSettings().level) await this.refreshToday();
      this.syncCurrentTask();
      if (this.chosenResourceId === id || !this.chosenResource()) {
        this.chosenResourceId = this.task.resource ? this.task.resource.id : '';
      }
      this.resourceMessage = target.custom ? '已删除我的资源' :
        '已删除内置资源，可在资源库底部恢复';
      this.linkMessage = '';
      if (this.formTargetId === id && this.formKind !== 'add') this.closeResourceForm();
      this.pendingDeleteId = '';
    } catch (error) {
      this.addMessage = '删除失败：' + String(error);
      this.pendingDeleteId = '';
    }
  }
  private async restoreHiddenResources(): Promise<void> {
    try {
      await this.repo.restoreHiddenResources();
      this.reloadResources();
      if (this.repo.getSettings().level) await this.refreshToday();
      this.syncCurrentTask();
      this.pendingDeleteId = '';
      this.resourceMessage = '已恢复全部内置资源';
    } catch (error) {
      this.resourceMessage = '恢复失败：' + String(error);
    }
  }
  private onSharedText(text: string): void {
    if (this.phase === 'loading') { this.pendingShareText = text; return; }
    this.openSharePanel(text);
  }
  private openSharePanel(text: string): void {
    const parsed: SharedParse = parseSharedResource(text);
    if (this.phase !== 'shareAdd' && this.phase !== 'loading') this.shareReturnPhase = this.phase;
    this.shareTitle = parsed.title;
    this.shareUrl = parsed.url;
    this.shareSkill = 'listening';
    this.shareMessage = parsed.message;
    this.shareSaved = false;
    this.phase = 'shareAdd';
  }
  private async saveSharedResource(): Promise<void> {
    const checked = validateCustomResource(this.shareTitle, this.shareUrl);
    if (!checked.ok) { this.shareMessage = checked.message; return; }
    try {
      await this.repo.addCustomResource(checked.title, checked.url, this.shareSkill);
      this.reloadResources();
      this.shareTitle = checked.title; this.shareUrl = checked.url;
      if (this.repo.getSettings().level) await this.refreshToday();
      this.shareSaved = true;
      this.shareMessage = '已添加到「' + this.skillLabel(this.shareSkill) + '」任务页的同级备选，可在今日任务里切换使用';
    } catch (error) {
      this.shareMessage = '保存失败：' + String(error);
    }
  }
  private closeSharePanel(): void {
    let target = this.shareReturnPhase;
    const hasLevel = this.repo.getSettings().level.length > 0;
    if (target === 'shareAdd' || target === 'loading') target = hasLevel ? 'home' : 'welcome';
    if (target === 'home' && !hasLevel) target = 'welcome';
    this.phase = target;
    this.shareSaved = false; this.shareMessage = '';
    if (target === 'home') {
      this.selectedTab = 0;
      this.refreshToday();
    } else if (target === 'taskDetail') {
      this.syncCurrentTask();
    }
  }
  private async toggleBookmark(id: string): Promise<void> {
    const saved = !this.bookmarks.includes(id);
    await this.repo.setBookmark(id, saved);
    this.bookmarks = await this.repo.getBookmarks();
  }
  private async markBroken(id: string): Promise<void> {
    await this.repo.reportLink(id); this.linkMessage = '已在本机记录“打不开”';
  }
  private speechTitle(): string {
    const choices: string[] = this.currentLevel === 'A1' ? ['打招呼', '自我介绍', '点咖啡'] :
      this.currentLevel === 'A2' ? ['问路', '购物', '点餐'] :
        this.currentLevel === 'B1' ? ['电话预约', '看医生', '表达意见'] :
          ['日常闲聊', '处理投诉', '面试寒暄'];
    return choices[new Date().getDate() % 3];
  }
  private speechSentences(): string[] {
    const choices: string[][] = this.currentLevel === 'A1' ?
      [['Hello, how are you?', 'Nice to meet you.'],
        ['My name is Alex.', 'I live in this city.'],
        ['Could I have a coffee, please?', 'Thank you.']] : this.currentLevel === 'A2' ?
      [['How can I get to the station?', 'Is it far from here?'],
        ['How much does this cost?', 'Do you have another size?'],
        ['I would like to order lunch.', 'Could I see the menu?']] : this.currentLevel === 'B1' ?
      [['I would like to make an appointment.', 'Is Tuesday available?'],
        ['I have had a headache since yesterday.', 'What should I do?'],
        ['In my opinion, this is helpful.', 'What do you think?']] :
      [['How has your week been?', 'What have you been working on?'],
        ['I would like to explain the issue.', 'Could we find a solution?'],
        ['It is a pleasure to meet you.', 'I would be happy to discuss my experience.']];
    return choices[new Date().getDate() % 3];
  }
  private taskSteps(): string[] {
    const resource = this.chosenResource();
    if (resource && resource.steps.length) return resource.steps;
    if (this.task.skill === 'listening') return ['盲听抓大意', '看文本再听', '跟读 3 句'];
    if (this.task.skill === 'reading') return ['通读抓大意', '圈 3 个生词', '回看问题或文本'];
    return ['听目标句示范', '跟读并录音回放', '自评流畅度与可理解度'];
  }

  @Builder
  private heading(title: string, detail: string) {
    Column({ space: 8 }) {
      Text(title).fontSize(30).fontWeight(FontWeight.Bold).fontColor('#18364A')
      Text(detail).fontSize(16).fontColor('#617483')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private wordSessionView() {
    Column({ space: 14 }) {
      Text('词汇学习').fontSize(30).fontWeight(FontWeight.Bold).fontColor('#18364A')
      Text((this.sessionIndex + 1) + ' / ' + this.session.length).fontSize(18)
      Progress({ value: this.sessionIndex + 1, total: this.session.length }).color('#176381')
      Blank()
      Text(this.session[this.sessionIndex].word).fontSize(40).fontWeight(FontWeight.Bold)
      Text(this.session[this.sessionIndex].phonetic).fontSize(19).fontColor('#617483')
      Button('🔊 美音发音').enabled(this.ttsReady).onClick(() => {
        if (!this.audio.speak(this.session[this.sessionIndex].word)) {
          this.ttsReady = false; this.audioMessage = '本机英语离线语音不可用';
        }
      })
      if (this.audioMessage) Text(this.audioMessage).fontSize(14).fontColor('#A45B3D')
      Row({ space: 8 }) {
        Button('剑桥词典 ↗').layoutWeight(1).onClick(() => {
          const link = this.resources.find((item) => item.id === 'dictionary-cambridge');
          if (link) this.openLearningLink(link.url + 'dictionary/english/' + this.session[this.sessionIndex].word);
        })
        Button('YouGlish ↗').layoutWeight(1).onClick(() => {
          const link = this.resources.find((item) => item.id === 'dictionary-youglish');
          if (link) this.openLearningLink(link.url + 'pronounce/' + this.session[this.sessionIndex].word + '/english');
        })
      }
      if (this.meaningShown) {
        Text(this.session[this.sessionIndex].pos + '  ' + this.session[this.sessionIndex].translation)
          .fontSize(20).fontColor('#18364A').margin({ top: 14 })
        Row({ space: 8 }) {
          Button('忘记').layoutWeight(1).onClick(() => { this.gradeSession('forgot'); })
          Button('模糊').layoutWeight(1).onClick(() => { this.gradeSession('fuzzy'); })
          Button('认识').layoutWeight(1).backgroundColor('#176381')
            .onClick(() => { this.gradeSession('known'); })
        }.margin({ top: 12 })
      } else {
        Button('显示释义').width('100%').height(55).backgroundColor('#176381')
          .onClick(() => { this.meaningShown = true; })
      }
      Blank()
      Button('返回今日').onClick(() => { this.phase = 'home'; this.refreshToday(); })
    }.padding(24).width('100%').height('100%')
  }

  @Builder
  private wordEndView() {
    Column({ space: 20 }) {
      this.heading('本次词汇完成', '已保存到本机')
      Text('认识 ' + this.knownCount + ' · 模糊 ' + this.fuzzyCount + ' · 忘记 ' + this.forgotCount)
        .fontSize(22).margin({ top: 32 })
      Text('新学 ' + this.sessionFresh + ' 个词').fontSize(18)
      Button('返回今日').height(54).width('100%').backgroundColor('#176381')
        .onClick(() => { this.phase = 'home'; this.selectedTab = 0; })
    }.padding(26).width('100%').height('100%')
  }

  @Builder
  private taskDetailView() {
    Scroll() {
      Column({ space: 15 }) {
        this.heading(this.task.title + '任务', '预计 ' + this.task.minutes + ' 分钟')
        if (this.task.skill === 'speaking') {
          Text('今日情景：' + this.speechTitle()).fontSize(21).fontWeight(FontWeight.Bold)
          Text('以下是应用内置练习示例句。').fontSize(14).fontColor('#617483')
          ForEach(this.speechSentences(), (line: string) => {
            Text(line).fontSize(18).fontColor('#18364A')
            Button('🔊 示范播放').enabled(this.ttsReady).onClick(() => {
              if (!this.audio.speak(line)) { this.ttsReady = false; this.audioMessage = '本机英语离线语音不可用'; }
            })
          })
        }
        Text('学习步骤').fontSize(20).fontWeight(FontWeight.Bold).margin({ top: 10 })
        ForEach(this.taskSteps(), (step: string, index: number) => {
          Text((index + 1) + '. ' + step).fontSize(16).lineHeight(25)
        })
        if (this.chosenResource()) {
          Text('今日资源：' + this.chosenResource()!.title + ' · ' + this.chosenResource()!.provider)
            .fontSize(16).margin({ top: 12 })
          Button('打开学习内容 ↗').width('100%').height(55).backgroundColor('#176381')
            .onClick(() => { this.openLearningLink(this.chosenResource()!.url); })
          if (!this.chosenIsListed()) {
            Row({ space: 8 }) {
              Button('替换').layoutWeight(1).height(46).fontSize(14)
                .fontColor('#176381').backgroundColor('#E8F4F7')
                .onClick(() => { this.replaceChosen(); })
              Button(this.pendingDeleteId === this.chosenResourceId ? '确认删除' : '删除').layoutWeight(1)
                .height(46).fontSize(14).fontColor('#B3261E').backgroundColor('#FBEAE5')
                .onClick(() => { this.deleteResource(this.chosenResourceId); })
            }.width('100%')
          }
        }
        if (this.linkMessage) Text(this.linkMessage).fontSize(14).fontColor('#176381')
        Text('同级备选').fontSize(18).fontWeight(FontWeight.Bold).margin({ top: 10 })
        Text('点条目切换使用；每条都可替换为我的链接或删除（仅影响本机）').fontSize(13).fontColor('#617483')
        if (this.task.alternatives.length === 0) {
          Text('暂无备选，可点下方按钮添加自己的资源链接').fontSize(14).fontColor('#617483')
        }
        ForEach(this.task.alternatives, (item: PlanResource) => {
          Row({ space: 6 }) {
            Button(this.alternativeLabel(item)).layoutWeight(1).height(52).fontSize(13)
              .padding({ left: 10, right: 10 })
              .labelStyle({ maxLines: 2, overflow: TextOverflow.Ellipsis })
              .backgroundColor(this.chosenResourceId === item.id ? '#176381' : '#E8F4F7')
              .fontColor(this.chosenResourceId === item.id ? '#FFFFFF' : '#18364A')
              .onClick(() => {
                this.chosenResourceId = item.id; this.pendingDeleteId = '';
                this.linkMessage = '已切换资源，可点击上方主按钮';
              })
            Button('替换').height(52).fontSize(12).padding({ left: 9, right: 9 })
              .fontColor('#176381').backgroundColor('#E8F4F7')
              .onClick(() => { this.startReplace(item, true); })
            Button(this.pendingDeleteId === item.id ? '确认删' : '删除').height(52).fontSize(12)
              .padding({ left: 9, right: 9 }).fontColor('#B3261E').backgroundColor('#FBEAE5')
              .onClick(() => { this.deleteResource(item.id); })
          }.width('100%')
        }, (item: PlanResource) => item.id + '-' + this.chosenResourceId + '-' + this.pendingDeleteId +
          '-' + item.title + '-' + (item.replaced === true ? 'r' : 'b'))
        if (this.resourceMessage) Text(this.resourceMessage).fontSize(14).fontColor('#176381')
        Button(this.addOpen ? '收起表单' : '＋ 添加我的资源').width('100%').height(48).fontSize(15)
          .backgroundColor('#E8F4F7').fontColor('#176381')
          .onClick(() => {
            if (this.addOpen) this.closeResourceForm();
            else this.openAddForm();
          })
        if (this.addOpen) {
          Column({ space: 8 }) {
            Text(this.formTitle()).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18364A')
            TextInput({ placeholder: '资源名称，如 BBC 6 Minute English', text: this.addTitle })
              .onChange((value: string) => { this.addTitle = value; this.addMessage = ''; })
            TextInput({ placeholder: '链接，如 https://example.com', text: this.addUrl })
              .onChange((value: string) => { this.addUrl = value; this.addMessage = ''; })
            Text(this.formHint())
              .fontSize(13).lineHeight(20).fontColor('#617483')
            Row({ space: 10 }) {
              Button('保存').layoutWeight(1).height(48).backgroundColor('#176381')
                .onClick(() => { this.saveResourceForm(false); })
              Button('取消').layoutWeight(1).height(48).backgroundColor('#E8F4F7').fontColor('#18364A')
                .onClick(() => { this.closeResourceForm(); })
            }.width('100%')
            if (this.formTargetReplaced()) {
              Button('恢复默认内置').width('100%').height(46).fontSize(14)
                .fontColor('#176381').backgroundColor('#E8F4F7')
                .onClick(() => { this.restoreFormDefault(false); })
            }
          }.width('100%').padding(12).alignItems(HorizontalAlign.Start)
            .backgroundColor('#F2F7F8').borderRadius(12)
        }
        if (this.addMessage) Text(this.addMessage).fontSize(14).fontColor('#A45B3D')
        if (this.task.skill === 'speaking') {
          Text('录音仅保存在本机').fontSize(14).fontColor('#617483').margin({ top: 15 })
          Button(this.isRecording ? '停止录音' : '开始录音 / 重录').width('100%')
            .onClick(() => { this.recordAction(); })
          if (this.hasRecording) {
            Button('回放录音').enabled(!this.recordingBusy).onClick(async () => {
              this.audioMessage = '正在回放…';
              const ok = await this.audio.play(() => { this.audioMessage = '回放结束，可重录或自评'; });
              if (ok) this.audioMessage = '正在回放录音（仅本机）';
              else this.audioMessage = '回放失败，请重录后再试';
            })
            Button('删除本次录音').enabled(!this.recordingBusy).onClick(async () => {
              try { await this.audio.deleteRecording(); }
              catch (error) { console.error('Delete recording failed: ' + String(error)); }
              this.hasRecording = false;
              this.audioMessage = '录音已删除';
            })
          }
          Text('流畅度 ' + this.fluency + ' / 5').fontSize(17)
          Row({ space: 5 }) {
            ForEach([1, 2, 3, 4, 5], (star: number) => {
              Button(star <= this.fluency ? '★' : '☆').layoutWeight(1).fontSize(22)
                .onClick(() => { this.fluency = star; })
            })
          }
          Text('可理解度 ' + this.intelligibility + ' / 5').fontSize(17)
          Row({ space: 5 }) {
            ForEach([1, 2, 3, 4, 5], (star: number) => {
              Button(star <= this.intelligibility ? '★' : '☆').layoutWeight(1).fontSize(22)
                .onClick(() => { this.intelligibility = star; })
            })
          }
        } else {
          if (this.task.skill === 'reading') {
            Text('生词数：' + this.unknownCount).fontSize(18)
            Row({ space: 16 }) {
              Button('－').onClick(() => { this.unknownCount = Math.max(0, this.unknownCount - 1); })
              Button('＋').onClick(() => { this.unknownCount = Math.min(20, this.unknownCount + 1); })
            }
          }
          Text('学习自评').fontSize(18).fontWeight(FontWeight.Bold)
          ForEach(this.task.skill === 'listening' ? ['听懂 <30%', '听懂 30–70%', '听懂 >70%'] :
            ['理解 <50%', '理解 50–80%', '理解 >80%'], (value: string) => {
            Button(value).width('100%').backgroundColor(this.rating === value ? '#176381' : '#E8F4F7')
              .fontColor(this.rating === value ? '#FFFFFF' : '#18364A')
              .onClick(() => { this.rating = value; })
          })
        }
        if (this.audioMessage) Text(this.audioMessage).fontSize(14).fontColor('#A45B3D')
        Button('提交打卡').width('100%').height(55).backgroundColor('#176381')
          .enabled(!this.recordingBusy && (this.task.skill === 'speaking' || this.rating.length > 0))
          .onClick(() => { this.submitTask(); })
        Button('返回今日').width('100%').onClick(async () => {
          this.audio.cancelPendingStart();
          if (this.isRecording) { await this.audio.stop(); this.isRecording = false; this.hasRecording = true; }
          this.phase = 'home'; this.refreshToday();
        })
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  @Builder
  private shareAddView() {
    Scroll() {
      Column({ space: 14 }) {
        this.heading('添加分享的学习资源', '来自系统分享，保存到本机的同级备选')
        Text('已从分享内容识别下面的信息，可修改后再保存。').fontSize(14).fontColor('#617483')
        Text('资源名称').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18364A')
        TextInput({ placeholder: '资源名称', text: this.shareTitle })
          .onChange((value: string) => { this.shareTitle = value; this.shareMessage = ''; })
        Text('链接').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18364A')
        TextInput({ placeholder: 'https://...', text: this.shareUrl })
          .onChange((value: string) => { this.shareUrl = value; this.shareMessage = ''; })
        Text('添加到哪类任务').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18364A')
        Row({ space: 6 }) {
          ForEach(['listening', 'speaking', 'reading'], (skill: string) => {
            Button(this.skillLabel(skill)).layoutWeight(1).height(46).fontSize(14)
              .backgroundColor(this.shareSkill === skill ? '#176381' : '#E8F4F7')
              .fontColor(this.shareSkill === skill ? '#FFFFFF' : '#18364A')
              .enabled(!this.shareSaved)
              .onClick(() => { this.shareSkill = skill; })
          })
        }.width('100%')
        Text('保存后出现在对应任务页的「同级备选」里，仅保存在本机，不上传、不验证网页内容；打开时仍需联网并通过系统浏览器。')
          .fontSize(13).lineHeight(20).fontColor('#617483')
        if (this.shareMessage) Text(this.shareMessage).fontSize(14).fontColor('#176381')
        if (!this.shareSaved) {
          Button('保存到本机').width('100%').height(54).backgroundColor('#176381')
            .onClick(() => { this.saveSharedResource(); })
        }
        Button(this.shareSaved ? '完成' : '取消').width('100%').height(52)
          .backgroundColor(this.shareSaved ? '#176381' : '#E8F4F7')
          .fontColor(this.shareSaved ? '#FFFFFF' : '#18364A')
          .onClick(() => { this.closeSharePanel(); })
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  @Builder
  private todayView() {
    this.heading('今日', '当前级别 ' + this.currentLevel + ' · 每日 ' + this.dailyMinutes + ' 分钟')
    Row({ space: 20 }) {
      Progress({ value: this.completedCount, total: 4, type: ProgressType.Ring })
        .width(88).height(88).color('#176381')
      Column({ space: 5 }) {
        Text(this.completedCount + ' / 4 已完成').fontSize(21).fontWeight(FontWeight.Bold)
        Text('连续学习 ' + this.streak + ' 天').fontSize(16).fontColor('#617483')
      }
    }.margin({ top: 16, bottom: 10 })
    if (this.completedCount === 4) Text('今日达标 ✓').fontSize(22).fontColor('#176381')
    Column({ space: 8 }) {
      Text(this.monthlyDueText()).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18364A')
      if (this.reviewBoostActive) {
        Text('巩固期至 ' + localDate(this.reviewBoostUntil) + '：每日新词减半，优先复习').fontSize(13).fontColor('#A45B3D')
      }
      Button(this.monthlyDue ? '开始月度小测' : '提前开始月度小测').width('100%')
        .backgroundColor(this.monthlyDue ? '#176381' : '#E8F4F7')
        .fontColor(this.monthlyDue ? '#FFFFFF' : '#176381')
        .onClick(() => { this.beginMonthly(); })
    }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor(this.monthlyDue ? '#FFF4E5' : '#F2F7F8').borderRadius(12)
      .margin({ bottom: 4 })
    Column({ space: 8 }) {
      Text('词汇 · ' + (this.vocabDone ? '已完成' : '未完成')).fontSize(21).fontWeight(FontWeight.Bold)
      Text('到期复习 ' + this.dueCount + ' · 新词 ' + this.freshCount + ' · 预计 ' +
        Math.max(3, Math.round(this.dailyMinutes * 0.3)) + ' 分钟').fontSize(16)
      if (this.vocabDone) Text('今天已学 ' + this.todayLearned + ' 词').fontSize(15).fontColor('#176381')
      Button(this.vocabDone ? '今日词汇已完成' : '开始学习').width('100%').enabled(!this.vocabDone)
        .onClick(() => { this.beginSession(); })
    }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor('#F2F7F8').borderRadius(12)
    ForEach(this.todayTasks, (item: PlanTask) => {
      Column({ space: 8 }) {
        Text(item.title + ' · ' + (item.completed ? '已完成' : '未完成'))
          .fontSize(21).fontWeight(FontWeight.Bold)
        if (item.resource) Text(item.resource.title + ' · ' + item.resource.provider)
          .fontSize(16).lineHeight(24)
        Text('预计 ' + item.minutes + ' 分钟' + (item.completed ? ' · 自评 ' + this.ratingText(item.ratingValue) : ''))
          .fontSize(15).fontColor('#617483')
        Text('同级备选 ' + item.alternatives.length + ' 条').fontSize(14).fontColor('#617483')
        Button('查看任务 / 切换资源').width('100%').onClick(() => { this.openTask(item); })
      }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor('#F2F7F8').borderRadius(12)
    }, (item: PlanTask) => item.skill)
    Text('本地词库 ' + this.loadedCount + ' 词').fontSize(14).fontColor('#617483')
  }

  @Builder
  private resourceView() {
    this.heading('资源库', '内容位于第三方网站，版权归原站')
    TextInput({ placeholder: '搜索标题或来源', text: this.resourceSearch })
      .onChange((value: string) => { this.resourceSearch = value; })
    Row({ space: 5 }) {
      ForEach(['all', 'listening', 'reading', 'speaking', 'dictionary', 'placement'],
        (skill: string) => {
          Button(skill === 'all' ? '全部' : skill === 'listening' ? '听' : skill === 'reading' ? '读' :
            skill === 'speaking' ? '说' : skill === 'dictionary' ? '查词' : '定级')
            .fontSize(12).layoutWeight(1).padding({ left: 0, right: 0 })
            .backgroundColor(this.skillFilter === skill ? '#176381' : '#E8F4F7')
            .fontColor(this.skillFilter === skill ? '#FFFFFF' : '#18364A')
            .onClick(() => { this.skillFilter = skill; })
        })
    }
    Row({ space: 5 }) {
      ForEach(['all', 'A1', 'A2', 'B1', 'B2'], (level: string) => {
        Button(level === 'all' ? '全部' : level).layoutWeight(1).fontSize(12)
          .padding({ left: 0, right: 0 })
          .backgroundColor(this.levelFilter === level ? '#176381' : '#E8F4F7')
          .fontColor(this.levelFilter === level ? '#FFFFFF' : '#18364A')
          .onClick(() => { this.levelFilter = level; })
      })
    }
    if (this.resourceMessage) Text(this.resourceMessage).fontSize(14).fontColor('#176381')
    if (this.linkMessage) Text(this.linkMessage).fontSize(14).fontColor('#176381')
    ForEach(this.filteredResources(), (item: ResourceRecord) => {
      Column({ space: 7 }) {
        Text(item.title).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#18364A')
        Text(this.libraryLabel(item)).fontSize(13).fontColor('#617483')
        Row({ space: 8 }) {
          Button('打开 ↗').layoutWeight(1).onClick(() => { this.openLearningLink(item.url); })
          Button(this.bookmarks.includes(item.id) ? '★ 已收藏' : '☆ 收藏').layoutWeight(1)
            .onClick(() => { this.toggleBookmark(item.id); })
          Button('打不开？').layoutWeight(1).onClick(() => { this.markBroken(item.id); })
        }
        Row({ space: 8 }) {
          Button('替换').layoutWeight(1).height(42).fontSize(14)
            .fontColor('#176381').backgroundColor('#E8F4F7')
            .onClick(() => { this.startReplace(item, false); })
          Button(this.pendingDeleteId === item.id ? '确认删除' : '删除').layoutWeight(1).height(42).fontSize(14)
            .fontColor('#B3261E').backgroundColor('#FBEAE5')
            .onClick(() => { this.deleteResource(item.id); })
        }
      }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor('#F2F7F8').borderRadius(12)
    }, (item: ResourceRecord) => item.id + '-' + item.title + '-' + (item.replaced === true ? 'r' : 'b') + '-' +
      (this.bookmarks.includes(item.id) ? 's' : 'n') + '-' + this.pendingDeleteId)
    if (this.hiddenCount > 0) {
      Column({ space: 8 }) {
        Text('已删除 ' + this.hiddenCount + ' 条内置资源').fontSize(14).fontColor('#617483')
        Button('全部恢复').width('100%').height(46).fontColor('#176381').backgroundColor('#E8F4F7')
          .onClick(() => { this.restoreHiddenResources(); })
      }.width('100%').margin({ top: 8 })
    }
  }

  @Builder
  private resourceEditView() {
    Scroll() {
      Column({ space: 14 }) {
        this.heading('替换学习资源', this.formKind === 'builtin' ?
          '用你的名称和链接替换内置资源，仅保存在本机' : '更新我的资源名称和链接')
        Text('资源名称').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18364A')
        TextInput({ placeholder: '资源名称', text: this.addTitle })
          .onChange((value: string) => { this.addTitle = value; this.addMessage = ''; })
        Text('链接').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18364A')
        TextInput({ placeholder: '链接，如 https://example.com', text: this.addUrl })
          .onChange((value: string) => { this.addUrl = value; this.addMessage = ''; })
        Text(this.formHint()).fontSize(13).lineHeight(20).fontColor('#617483')
        if (this.addMessage) Text(this.addMessage).fontSize(14).fontColor('#A45B3D')
        Button('保存替换').width('100%').height(54).backgroundColor('#176381')
          .onClick(() => { this.saveResourceForm(true); })
        if (this.formTargetReplaced()) {
          Button('恢复默认内置链接').width('100%').height(48).fontColor('#176381').backgroundColor('#E8F4F7')
            .onClick(() => { this.restoreFormDefault(true); })
        }
        Button('取消').width('100%').height(48).fontColor('#18364A').backgroundColor('#E8F4F7')
          .onClick(() => {
            this.closeResourceForm();
            this.phase = 'home';
            this.selectedTab = 1;
          })
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  @Builder
  private statCell(value: string, label: string) {
    Column({ space: 4 }) {
      Text(value).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#176381')
      Text(label).fontSize(13).fontColor('#617483')
    }.layoutWeight(1)
  }

  @Builder
  private skillRow(label: string, value: number) {
    Row({ space: 10 }) {
      Text(label).width(44).fontSize(15).fontColor('#18364A')
      Progress({ value: value, total: Math.max(1, this.statStudyDays) })
        .layoutWeight(1).color('#176381')
      Text(value + ' 天').width(50).fontSize(14).fontColor('#617483').textAlign(TextAlign.End)
    }.width('100%')
  }

  @Builder
  private monthlyVocabView() {
    Column({ space: 14 }) {
      this.heading('月度小测 · 词汇卷', '共 ' + this.mQuestions.length + ' 题，看英文选中文')
      Text((this.mIndex + 1) + ' / ' + this.mQuestions.length).fontSize(16).fontColor('#617483')
      Progress({ value: this.mIndex + 1, total: this.mQuestions.length }).color('#176381')
      Blank()
      Text(this.mQuestions[this.mIndex].word).fontSize(40).fontWeight(FontWeight.Bold).fontColor('#18364A')
        .width('100%').textAlign(TextAlign.Center)
      ForEach(this.mQuestions[this.mIndex].options, (option: string) => {
        Button(option).width('100%').height(60).fontSize(17).fontColor('#18364A').backgroundColor('#E8F4F7')
          .onClick(() => { this.answerMonthly(option); })
      }, (option: string, index: number) => 'mqv-' + this.mIndex + '-' + index + '-' + option)
      Blank()
      Text('答完自动进入听力、口语、阅读自评').fontSize(13).fontColor('#617483')
    }.padding(24).width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private monthlyTasksView() {
    Scroll() {
      Column({ space: 14 }) {
        this.heading('月度小测 · 综合任务', '听力/阅读完成 3 条自检，口语录音后自评')
        Text('① 听力自评（10 分钟以内）').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A')
        if (this.monthlyResource('listening')) {
          Text('本月资源：' + this.monthlyResource('listening')!.title + ' · ' +
            this.monthlyResource('listening')!.provider).fontSize(15).fontColor('#18364A')
          Button('打开听力资源 ↗').width('100%').fontColor('#176381').backgroundColor('#E8F4F7')
            .onClick(() => { this.openLearningLink(this.monthlyResource('listening')!.url); })
        }
        ForEach(['能说出大意', '抓到关键信息', '生词不超过几个'], (label: string, index: number) => {
          Button((this.mListenChecks[index] ? '☑ ' : '☐ ') + label).width('100%').fontSize(15)
            .fontColor('#18364A').backgroundColor('#F2F7F8')
            .onClick(() => { this.toggleCheck(true, index); })
        }, (label: string, index: number) => 'lc-' + index + '-' + this.mListenChecks[index])
        Text('自评：这次听懂了多少？').fontSize(15).fontColor('#617483')
        Row({ space: 6 }) {
          ForEach(['听懂 <30%', '听懂 30–70%', '听懂 >70%'], (value: string) => {
            Button(value).layoutWeight(1).fontSize(12).padding({ left: 0, right: 0 })
              .backgroundColor(this.mListeningRating === value ? '#176381' : '#E8F4F7')
              .fontColor(this.mListeningRating === value ? '#FFFFFF' : '#18364A')
              .onClick(() => { this.mListeningRating = value; })
          })
        }

        Text('② 阅读自评').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A').margin({ top: 8 })
        if (this.monthlyResource('reading')) {
          Text('本月资源：' + this.monthlyResource('reading')!.title + ' · ' +
            this.monthlyResource('reading')!.provider).fontSize(15).fontColor('#18364A')
          Button('打开阅读资源 ↗').width('100%').fontColor('#176381').backgroundColor('#E8F4F7')
            .onClick(() => { this.openLearningLink(this.monthlyResource('reading')!.url); })
        }
        ForEach(['能说出大意', '抓到关键信息', '生词不超过几个'], (label: string, index: number) => {
          Button((this.mReadChecks[index] ? '☑ ' : '☐ ') + label).width('100%').fontSize(15)
            .fontColor('#18364A').backgroundColor('#F2F7F8')
            .onClick(() => { this.toggleCheck(false, index); })
        }, (label: string, index: number) => 'rc-' + index + '-' + this.mReadChecks[index])
        Text('自评：这篇读懂了多少？').fontSize(15).fontColor('#617483')
        Row({ space: 6 }) {
          ForEach(['理解 <50%', '理解 50–80%', '理解 >80%'], (value: string) => {
            Button(value).layoutWeight(1).fontSize(12).padding({ left: 0, right: 0 })
              .backgroundColor(this.mReadingRating === value ? '#176381' : '#E8F4F7')
              .fontColor(this.mReadingRating === value ? '#FFFFFF' : '#18364A')
              .onClick(() => { this.mReadingRating = value; })
          })
        }

        Text('③ 口语录音（30–60 秒）与自评').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A').margin({ top: 8 })
        Text('本月情景：' + this.monthlySpeechTitle()).fontSize(18).fontColor('#18364A')
        Text('参考表达（应用内置练习示例句）：').fontSize(14).fontColor('#617483')
        ForEach(this.monthlySpeechSentences(), (line: string, index: number) => {
          Text(line).fontSize(17).fontColor('#18364A')
          Button('🔊 示范播放').enabled(this.ttsReady).height(38).fontSize(13)
            .onClick(() => {
              if (!this.audio.speak(line)) { this.ttsReady = false; this.audioMessage = '本机英语离线语音不可用'; }
            })
        }, (line: string, index: number) => 'mss-' + index)
        Text('录音仅保存在本机').fontSize(14).fontColor('#617483')
        Button(this.isRecording ? '停止录音' : (this.hasRecording ? '重新录音' : '开始录音（30–60 秒）'))
          .width('100%').onClick(() => { this.recordAction(); })
        if (this.hasRecording) {
          Button('回放录音').enabled(!this.recordingBusy).onClick(async () => {
            this.audioMessage = '正在回放…';
            const ok = await this.audio.play(() => { this.audioMessage = '回放结束，可重录或自评'; });
            if (ok) this.audioMessage = '正在回放录音（仅本机）'; else this.audioMessage = '回放失败，请重录后再试';
          })
          Button('删除录音').enabled(!this.recordingBusy).onClick(async () => {
            try { await this.audio.deleteRecording(); }
            catch (error) { console.error('Delete monthly recording failed: ' + String(error)); }
            this.hasRecording = false;
            this.audioMessage = '录音已删除';
          })
        }
        if (this.audioMessage) Text(this.audioMessage).fontSize(14).fontColor('#A45B3D')
        Text('回放后自评：流畅度 ' + this.mFluency + ' / 5').fontSize(16)
        Row({ space: 6 }) {
          ForEach([1, 2, 3, 4, 5], (star: number) => {
            Button(star <= this.mFluency ? '★' : '☆').layoutWeight(1).fontSize(20)
              .onClick(() => { this.mFluency = star; })
          })
        }
        Text('词汇 ' + this.mVocabStars + ' / 5').fontSize(16)
        Row({ space: 6 }) {
          ForEach([1, 2, 3, 4, 5], (star: number) => {
            Button(star <= this.mVocabStars ? '★' : '☆').layoutWeight(1).fontSize(20)
              .onClick(() => { this.mVocabStars = star; })
          })
        }
        Text('可理解度 ' + this.mIntelligibility + ' / 5').fontSize(16)
        Row({ space: 6 }) {
          ForEach([1, 2, 3, 4, 5], (star: number) => {
            Button(star <= this.mIntelligibility ? '★' : '☆').layoutWeight(1).fontSize(20)
              .onClick(() => { this.mIntelligibility = star; })
          })
        }
        if (this.mMessage) Text(this.mMessage).fontSize(14).fontColor('#A45B3D')
        Button('生成月度报告').width('100%').height(55).backgroundColor('#176381')
          .enabled(!this.recordingBusy && this.mListeningRating.length > 0 && this.mReadingRating.length > 0)
          .onClick(() => { this.submitMonthly(); })
        if (this.mListeningRating.length === 0 || this.mReadingRating.length === 0) {
          Text('请先完成听力和阅读自评').fontSize(13).fontColor('#617483')
        }
        Button('放弃本次小测').width('100%').onClick(async () => {
          this.audio.cancelPendingStart();
          if (this.isRecording) { await this.audio.stop(); this.isRecording = false; }
          await this.audio.deleteRecording();
          this.hasRecording = false;
          this.phase = 'home';
          await this.refreshToday();
        })
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  @Builder
  private monthlyReportView() {
    Scroll() {
      Column({ space: 14 }) {
        this.heading(this.mHistory ? '月度报告' : '月度报告已生成', '学习进度评估，不是官方等级证书')
        Column({ space: 4 }) {
          Text(String(this.mReport!.totalScore)).fontSize(58).fontWeight(FontWeight.Bold).fontColor('#176381')
          Text('综合评估分 · ' + localDate(this.mReport!.finishedAt)).fontSize(14).fontColor('#617483')
        }.width('100%').alignItems(HorizontalAlign.Center).padding(18)
          .backgroundColor('#F2F7F8').borderRadius(12)
        Column({ space: 8 }) {
          Text('分项').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#18364A')
          Text('词汇 ' + this.mReport!.vocabCorrect + ' / ' + this.mReport!.vocabTotal + ' → ' +
            this.mReport!.vocabScore + ' 分（权重 60%）').fontSize(16).fontColor('#18364A')
          Text('任务完成率 ' + Math.round(this.mReport!.completionRate * 100) + '%（' +
            this.mReport!.completedTasks + ' / ' + this.mReport!.possibleTasks + '，权重 20%）')
            .fontSize(16).fontColor('#18364A')
          Text('自评均分 ' + this.mReport!.selfAvg + ' / 5（权重 20%）').fontSize(16).fontColor('#18364A')
          Text('听力：' + this.mReport!.listeningRating + ' · 阅读：' + this.mReport!.readingRating)
            .fontSize(14).fontColor('#617483')
          Text('口语：流畅度 ' + this.mReport!.fluency + ' · 词汇 ' + this.mReport!.vocabStars +
            ' · 可理解度 ' + this.mReport!.intelligibility).fontSize(14).fontColor('#617483')
        }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
          .backgroundColor('#F2F7F8').borderRadius(12)
        Column({ space: 8 }) {
          Text('评估周期学习概况').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#18364A')
          Text('评估周期 ' + this.mReport!.periodStart + ' 至 ' + this.mReport!.periodEnd +
            '（' + this.mReport!.periodDays + ' 天）').fontSize(14).fontColor('#18364A')
          Text('学习 ' + this.mReport!.studyDays + ' 天 · 约 ' + this.mReport!.totalMinutes +
            ' 分钟 · 完成 ' + this.mReport!.completedTasks + ' 项任务').fontSize(15).fontColor('#18364A')
          Text('累计已学 ' + this.mReport!.learned + ' 词 · 已掌握 ' + this.mReport!.mastered + ' 词')
            .fontSize(15).fontColor('#18364A')
        }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
          .backgroundColor('#F2F7F8').borderRadius(12)
        Column({ space: 8 }) {
          Text('结论与建议').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#18364A')
          Text(this.mReport!.message).fontSize(16).lineHeight(25).fontColor('#18364A')
          if (this.mReport!.levelAfter) {
            Text('已升级到 ' + this.mReport!.levelAfter + '，词带与资源池已更新。')
              .fontSize(15).fontColor('#176381')
          }
        }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
          .backgroundColor('#F2F7F8').borderRadius(12)
        if (!this.mHistory && this.mReport!.suggestion === 'upgrade' && !this.mReport!.levelAfter) {
          Button('升级到 ' + this.mReport!.suggestedLevel + '（切换词带与资源）').width('100%').height(54)
            .backgroundColor('#176381').onClick(() => { this.acceptUpgrade(); })
          Button('暂不升级，保持 ' + this.mReport!.levelBefore).width('100%').height(50)
            .fontColor('#176381').backgroundColor('#E8F4F7').onClick(() => { this.declineUpgrade(); })
        }
        if (this.mHistory && this.mReport!.suggestion === 'upgrade' && !this.mReport!.levelAfter) {
          Text('当时未选择升级，保持 ' + this.mReport!.levelBefore + '。').fontSize(14).fontColor('#617483')
        }
        if (this.mMessage) Text(this.mMessage).fontSize(14).fontColor('#176381')
        Text('说明：' + REPORT_DISCLAIMER + '报告基于本机学习记录生成。')
          .fontSize(13).fontColor('#617483')
        Button('返回进度').width('100%').height(50).margin({ top: 8 }).onClick(async () => {
          this.phase = 'home'; this.selectedTab = 2; await this.loadProgressTab();
        })
        Button('返回今日').width('100%').height(48).fontColor('#176381').backgroundColor('#E8F4F7')
          .onClick(async () => {
            this.phase = 'home'; this.selectedTab = 0; await this.refreshToday();
          })
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  @Builder
  private policySection(title: string, body: string) {
    Column({ space: 4 }) {
      Text(title).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#18364A')
      Text(body).fontSize(15).lineHeight(25).fontColor('#18364A')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private privacyView() {
    Scroll() {
      Column({ space: 12 }) {
        this.heading('隐私政策', '生效日期：2026-12-19')
        Text('日常英语 DailyTalk（com.yongjie.dailytalk）是纯本地的成人日常英语自学辅助工具。')
          .fontSize(16).lineHeight(26).fontColor('#18364A')
        this.policySection('1. 我们收集什么',
          '不收集、不上传任何个人信息。应用无账号体系、无广告、无统计或分析 SDK，也不会把学习数据发送到任何服务器。')
        this.policySection('2. 保存在本机的数据',
          '学习记录、词卡进度、测评与月度报告、收藏、设置，以及你自行添加或从系统分享接收的备选资源（名称、链接与对应技能）保存在本机应用数据库与偏好设置中；对内置资源的替换（名称与链接）及删除记录同样只保存在本机。口语录音保存在应用本机目录。从系统分享面板选择本应用时，分享文字仅在本机用于识别名称与链接，不会上传，是否保存由你确认。')
        this.policySection('3. 权限说明',
          '麦克风权限（ohos.permission.MICROPHONE）用于口语录音，且只在你主动点击“开始录音”时申请；拒绝后仍可使用除录音以外的全部功能，录音可随时删除。另声明网络状态查询权限（ohos.permission.GET_NETWORK_INFO，系统自动授予、无弹窗），仅用于判断是否联网并在无网络时提示，应用不发起任何网络请求、不上传数据。不申请位置、通讯录、存储、相机等权限。')
        this.policySection('4. 第三方学习资源',
          '听力、阅读、口语和词典内容通过系统浏览器打开第三方网站，适用该网站自己的隐私政策与版权条款。本应用不内嵌其内容，也不会向第三方传递你的学习数据。')
        this.policySection('5. 数据删除',
          '可在「我的 → 清空数据」一键删除全部本机数据；卸载应用也会同时删除本机数据。')
        this.policySection('6. 未成年人',
          '本应用面向成年人的日常英语自学，不面向儿童，也不包含任何课程售卖或培训服务。')
        this.policySection('7. 政策更新与联系',
          '隐私政策更新会在应用内和开源仓库公布。如有疑问，请通过 GitHub 仓库 yyj7315/dailytalk 的 Issues 联系。')
        Button('返回我的').width('100%').height(50).fontColor('#176381').backgroundColor('#E8F4F7')
          .onClick(() => { this.phase = 'home'; this.selectedTab = 3; })
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  @Builder
  private progressView() {
    this.heading('进度', '数据只保存在本机，按每日任务完成情况汇总')
    Row({ space: 8 }) {
      this.statCell(this.statStreak + ' 天', '连续学习')
      this.statCell(this.statStudyDays + ' 天', '累计学习')
      this.statCell(this.statMinutes + ' 分钟', '累计时长（约）')
    }.padding(14).width('100%').backgroundColor('#F2F7F8').borderRadius(12)
      .margin({ top: 8 })
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Button('‹').width(44).height(40).fontSize(20).fontColor('#18364A')
          .backgroundColor('#E8F4F7').onClick(() => { this.changeMonth(-1); })
        Text(this.monthTitle).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#18364A')
          .layoutWeight(1).textAlign(TextAlign.Center)
        Button('›').width(44).height(40).fontSize(20).fontColor('#18364A')
          .backgroundColor('#E8F4F7').enabled(this.canGoNextMonth())
          .onClick(() => { this.changeMonth(1); })
      }.width('100%')
      Row() {
        ForEach(['一', '二', '三', '四', '五', '六', '日'], (day: string) => {
          Text(day).fontSize(12).fontColor('#617483').layoutWeight(1).textAlign(TextAlign.Center)
        })
      }.width('100%')
      ForEach(this.weeks(), (week: HeatCell[], weekIndex: number) => {
        Row({ space: 4 }) {
          ForEach(week, (cell: HeatCell, cellIndex: number) => {
            Text(cell.inMonth ? String(cell.day) : '')
              .fontSize(13).textAlign(TextAlign.Center)
              .fontColor(this.heatTextColor(cell.level))
              .fontWeight(cell.isToday ? FontWeight.Bold : FontWeight.Normal)
              .width(36).height(36).padding(0)
              .backgroundColor(cell.inMonth ? this.heatColor(cell.level) : '#00000000')
              .borderRadius(7)
              .border({ width: cell.isToday ? 2 : 0, color: '#18364A' })
          }, (cell: HeatCell, cellIndex: number) =>
            (cell.date ? cell.date : 'pad-' + cellIndex) + '-' + cell.level + (cell.isToday ? '-t' : ''))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }, (week: HeatCell[], weekIndex: number) =>
        this.viewYear + '-' + this.viewMonth + '-w' + weekIndex + '-' + (week[0].date ? week[0].date : 'pad'))
      Row({ space: 5 }) {
        Text('少').fontSize(12).fontColor('#617483')
        ForEach([0, 1, 2, 3, 4], (level: number) => {
          Text('').width(15).height(15).backgroundColor(this.heatColor(level)).borderRadius(3)
        })
        Text('多').fontSize(12).fontColor('#617483')
        Text('每格为当天完成的任务数（0–4 项）').fontSize(12).fontColor('#617483')
          .margin({ left: 6 }).layoutWeight(1)
      }.width('100%')
      Text('最长连续 ' + this.statLongest + ' 天').fontSize(14).fontColor('#617483')
    }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor('#F2F7F8').borderRadius(12)

    Column({ space: 10 }) {
      Text('词汇掌握').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A')
      Row({ space: 8 }) {
        this.statCell(String(this.statLearned), '已学词')
        this.statCell(String(this.statMastered), '已掌握')
        this.statCell(String(this.statLearning), '学习中')
        this.statCell(String(this.statDue), '今日到期')
      }.width('100%')
      Progress({ value: this.statMastered, total: Math.max(1, this.statLearned) })
        .color('#176381').width('100%')
      Text('已掌握 = 复习间隔达到 30 天及以上的词；到期词会排进今日词汇任务。')
        .fontSize(13).fontColor('#617483')
    }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor('#F2F7F8').borderRadius(12)

    Column({ space: 10 }) {
      Text('各技能累计完成天数').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A')
      this.skillRow('词汇', this.skillVocab)
      this.skillRow('听力', this.skillListening)
      this.skillRow('口语', this.skillSpeaking)
      this.skillRow('阅读', this.skillReading)
    }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor('#F2F7F8').borderRadius(12)

    Column({ space: 10 }) {
      Text('月度小测与报告').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A')
      Text(this.monthlyDueText()).fontSize(15).fontColor('#617483')
      if (this.reviewBoostActive) {
        Text('巩固期至 ' + localDate(this.reviewBoostUntil) + '：每日新词减半，优先复习').fontSize(13).fontColor('#A45B3D')
      }
      Button(this.monthlyDue ? '开始月度小测' : '提前开始月度小测').width('100%').backgroundColor('#176381')
        .onClick(() => { this.beginMonthly(); })
      if (this.monthlyReports.length === 0) {
        Text('暂无月度报告').fontSize(14).fontColor('#617483')
      }
      ForEach(this.monthlyReports, (item: MonthlyReport) => {
        Button(localDate(item.finishedAt) + ' · 综合 ' + item.totalScore + ' 分 · ' +
          suggestionLabel(item.suggestion) + (item.levelAfter ? ' → ' + item.levelAfter : '') + ' · 查看')
          .width('100%').fontSize(14).fontColor('#176381').backgroundColor('#E8F4F7')
          .onClick(() => { this.openMonthlyHistory(item); })
      }, (item: MonthlyReport) => 'monthly-' + item.finishedAt)
      Text('每 30 天一次，10–15 分钟：词汇 20 题 + 听力/阅读自检 + 口语录音自评。')
        .fontSize(13).fontColor('#617483')
    }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor('#F2F7F8').borderRadius(12)

    Column({ space: 10 }) {
      Text('定级与测评记录').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18364A')
      if (this.assessments.length === 0) {
        Text('暂无记录').fontSize(15).fontColor('#617483')
      }
      ForEach(this.assessments, (item: AssessmentRecord) => {
        Text(this.assessmentLabel(item)).fontSize(15).fontColor('#18364A')
      }, (item: AssessmentRecord) => item.type + '-' + item.finishedAt + '-' + item.levelAfter + '-' + item.totalScore)
      Text('定级评估与月度小测结果都只保存在本机。')
        .fontSize(13).fontColor('#617483').margin({ top: 4 })
    }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor('#F2F7F8').borderRadius(12)
  }

  build() {
    Column() {
      if (this.phase === 'loading') {
        Column({ space: 20 }) {
          Text('日常英语').fontSize(30).fontWeight(FontWeight.Bold)
          Text('正在准备本地词库').fontSize(18)
          Text(this.loadedCount + ' / 5000 词').fontSize(16)
          LoadingProgress().width(48).height(48)
        }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.phase === 'error') {
        Column({ space: 18 }) {
          Text('启动遇到问题').fontSize(28)
          Text(this.errorText).fontSize(16)
          Button('重试').onClick(() => { this.phase = 'loading'; this.load(); })
        }.padding(26).layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.phase === 'welcome') {
        Column({ space: 24 }) {
          this.heading('日常英语', 'DailyTalk · 从适合自己的难度开始')
          Text('每天一点，按自己的节奏练习日常英语。')
            .fontSize(20).margin({ top: 28 })
          Text('学习进度和测评结果只保存在本机。无需账号，不上传个人数据。第三方学习内容会用系统浏览器打开。')
            .fontSize(17).lineHeight(28).fontColor('#617483')
          Blank()
          Button('开始设置').width('100%').height(56).backgroundColor('#176381')
            .onClick(() => { this.phase = 'minutes'; })
        }.padding(26).width('100%').height('100%')
      } else if (this.phase === 'minutes') {
        Column({ space: 18 }) {
          this.heading('每天学多久？', '选一个容易坚持的时长')
          ForEach([15, 25, 35], (minutes: number) => {
            Button(minutes + ' 分钟 / 天').width('100%').height(64).fontSize(20)
              .backgroundColor(this.dailyMinutes === minutes ? '#176381' : '#E8F4F7')
              .fontColor(this.dailyMinutes === minutes ? '#FFFFFF' : '#18364A')
              .onClick(() => { this.dailyMinutes = minutes; })
          })
          Blank()
          Button('继续定级').width('100%').height(56).backgroundColor('#176381')
            .onClick(async () => {
              await this.repo.saveDailyMinutes(this.dailyMinutes);
              this.beginPlacement();
            })
        }.padding(26).width('100%').height('100%')
      } else if (this.phase === 'recognition') {
        Column({ space: 18 }) {
          this.heading('认识这个词吗？', '词汇估测')
          Text((this.recognitionIndex + 1) + ' / 60').fontSize(16).fontColor('#617483')
          Progress({ value: this.recognitionIndex + 1, total: 60 }).color('#176381')
          Blank()
          Text(this.sample[this.recognitionIndex].word).fontSize(42)
            .fontWeight(FontWeight.Bold).fontColor('#18364A')
            .width('100%').textAlign(TextAlign.Center)
          Text('按你是否知道词义作答，不必猜。').fontSize(16).fontColor('#617483')
          Blank()
          Button('认识').width('100%').height(60).backgroundColor('#176381')
            .onClick(() => { this.recognize(true); })
          Button('不认识').width('100%').height(60).fontColor('#176381')
            .backgroundColor('#E8F4F7').onClick(() => { this.recognize(false); })
        }.padding(26).width('100%').height('100%')
      } else if (this.phase === 'quiz') {
        Column({ space: 15 }) {
          this.heading('确认词义', '释义抽查')
          Text((this.questionIndex + 1) + ' / ' + this.quiz.length)
            .fontSize(16).fontColor('#617483')
          Progress({ value: this.questionIndex + 1, total: this.quiz.length }).color('#176381')
          Text(this.quiz[this.questionIndex].word).fontSize(38)
            .fontWeight(FontWeight.Bold).margin({ top: 45, bottom: 24 })
          ForEach(this.quiz[this.questionIndex].options, (option: string) => {
            Button(option).width('100%').height(62).fontSize(17)
              .fontColor('#18364A').backgroundColor('#E8F4F7')
              .onClick(() => { this.answer(option); })
          })
          Blank()
        }.padding(26).width('100%').height('100%')
      } else if (this.phase === 'result') {
        Scroll() {
          Column({ space: 15 }) {
            this.heading('你的起点', '定级结果')
            Text(this.resultLevel()).fontSize(58).fontWeight(FontWeight.Bold)
              .fontColor('#176381').width('100%').textAlign(TextAlign.Center)
              .margin({ top: 20 })
            Text('估测词量：约 ' + this.vocabScore + ' 词').fontSize(19)
            Text('词义抽查：' + this.quizCorrect + ' / ' + this.quiz.length).fontSize(16)
            Text('估测结果仅供参考，用于匹配内容难度。')
              .fontSize(15).fontColor('#617483')
            Text('每日计划：' + this.dailyMinutes + ' 分钟，约 ' +
              dailyNewWords(this.resultLevel()) + ' 个新词。').fontSize(17).margin({ top: 12 })
            Text('可用外部测试校准').fontSize(18).margin({ top: 18 })
            Button('用 EF SET 50 免费测试校准 ↗').width('100%').height(50)
              .fontColor('#176381').backgroundColor('#E8F4F7')
              .onClick(() => { this.openPlacement('placement-ef-set-50'); })
            Button('EF SET Quick Check ↗').width('100%').height(50)
              .fontColor('#176381').backgroundColor('#E8F4F7')
              .onClick(() => { this.openPlacement('placement-ef-quick'); })
            Text('已有外部结果？选择级别覆盖估测').fontSize(15).margin({ top: 12 })
            Row({ space: 8 }) {
              ForEach(['A1', 'A2', 'B1', 'B2'], (level: string) => {
                Button(level).layoutWeight(1).height(46)
                  .backgroundColor(this.chosenExternal === level ? '#176381' : '#E8F4F7')
                  .fontColor(this.chosenExternal === level ? '#FFFFFF' : '#18364A')
                  .onClick(() => { this.chosenExternal = level; })
              })
            }
            Button(this.chosenExternal ? '采用外部结果并进入' : '跳过外部校准并进入')
              .width('100%').height(56).backgroundColor('#176381').margin({ top: 16 })
              .onClick(() => { this.saveResult(); })
          }.padding(26).width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1)
      } else if (this.phase === 'wordSession') {
        this.wordSessionView()
      } else if (this.phase === 'wordEnd') {
        this.wordEndView()
      } else if (this.phase === 'taskDetail') {
        this.taskDetailView()
      } else if (this.phase === 'monthlyVocab') {
        this.monthlyVocabView()
      } else if (this.phase === 'monthlyTasks') {
        this.monthlyTasksView()
      } else if (this.phase === 'monthlyReport') {
        this.monthlyReportView()
      } else if (this.phase === 'shareAdd') {
        this.shareAddView()
      } else if (this.phase === 'resourceEdit') {
        this.resourceEditView()
      } else if (this.phase === 'privacy') {
        this.privacyView()
      } else if (this.phase === 'about') {
        Scroll() {
          Column({ space: 18 }) {
            this.heading('关于与来源', '日常英语 · DailyTalk')
            Text('纯本地学习辅助工具。进度保存在本机，不需账号，不上传个人数据。')
              .fontSize(16).lineHeight(26)
            Text('麦克风仅在主动开始口语录音时请求；录音保存在应用本机目录，可在口语任务页删除，拒绝权限仍可自评打卡。')
              .fontSize(16).lineHeight(26)
            Text('NGSL 1.2、NGSL-Spoken、NGSL-GR：Browne & Culligan，CC BY-SA 4.0。')
              .fontSize(16).lineHeight(26)
            Text('ECDICT：Copyright Linwei，MIT 许可。仅使用少量词典字段。')
              .fontSize(16).lineHeight(26)
            Text('应用代码采用 MIT 许可，公开仓库 yyj7315/dailytalk。')
              .fontSize(16).lineHeight(26)
            Button('查看开源仓库 ↗').width('100%').height(48)
              .fontColor('#176381').backgroundColor('#E8F4F7')
              .onClick(() => { this.openUrl('https://github.com/yyj7315/dailytalk'); })
            Text('第三方文章、音频、视频版权归原站及权利人。本应用只提供入口，通过系统浏览器访问。')
              .fontSize(16).lineHeight(26)
            Button('返回我的').width('100%').margin({ top: 20 })
              .onClick(() => { this.selectedTab = 3; this.phase = 'home'; })
          }.padding(26).width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1)
      } else {
        Column() {
          Scroll() {
            Column({ space: 16 }) {
              if (this.selectedTab === 0) {
                this.todayView()
              } else if (this.selectedTab === 1) {
                this.resourceView()
              } else if (this.selectedTab === 2) {
                this.progressView()
              } else {
                this.heading('我的', '本地学习设置')
                Text('当前级别  ' + this.currentLevel).fontSize(21).fontColor('#176381')
                Text('每日目标 ' + this.dailyMinutes + ' 分钟').fontSize(18).margin({ top: 10 })
                Row({ space: 8 }) {
                  ForEach([15, 25, 35], (minutes: number) => {
                    Button(minutes + ' 分钟').layoutWeight(1)
                      .backgroundColor(this.dailyMinutes === minutes ? '#176381' : '#E8F4F7')
                      .fontColor(this.dailyMinutes === minutes ? '#FFFFFF' : '#18364A')
                      .onClick(() => { this.changeDailyMinutes(minutes); })
                  })
                }.width('100%')
                if (this.reviewBoostActive) {
                  Text('巩固期至 ' + localDate(this.reviewBoostUntil) + '：每日新词减半，优先复习到期词')
                    .fontSize(14).fontColor('#A45B3D')
                }
                Button('重新定级').width('100%').height(52).margin({ top: 16 })
                  .backgroundColor('#176381').onClick(() => { this.beginPlacement(); })
                Button('隐私政策').width('100%').height(52)
                  .fontColor('#176381').backgroundColor('#E8F4F7')
                  .onClick(() => { this.phase = 'privacy'; })
                Button('关于 / 开源与来源声明').width('100%').height(52)
                  .fontColor('#176381').backgroundColor('#E8F4F7')
                  .onClick(() => { this.phase = 'about'; })
                Button('清空本机数据').width('100%').height(52)
                  .fontColor('#B3261E').backgroundColor('#FDECEA')
                  .onClick(() => { this.confirmClear = true; })
                if (this.confirmClear) {
                  Column({ space: 8 }) {
                    Text('确认清空本机全部学习数据？').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#B3261E')
                    Text('将删除全部学习记录、词卡进度、测评报告、收藏与自行添加的资源，且无法恢复。应用会回到初始设置。')
                      .fontSize(14).lineHeight(23).fontColor('#18364A')
                    Row({ space: 8 }) {
                      Button('取消').layoutWeight(1).backgroundColor('#E8F4F7').fontColor('#18364A')
                        .onClick(() => { this.confirmClear = false; })
                      Button('确认清空').layoutWeight(1).backgroundColor('#B3261E').fontColor('#FFFFFF')
                        .onClick(() => { this.clearAllData(); })
                    }.width('100%')
                  }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
                    .backgroundColor('#FDECEA').borderRadius(12).border({ width: 1, color: '#B3261E' })
                }
                if (this.mMessage) Text(this.mMessage).fontSize(14).fontColor('#A45B3D')
              }
            }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1)
          Row() {
            ForEach(this.tabs, (tab: string, index: number) => {
              Text(tab).fontSize(16).fontColor(this.selectedTab === index ? '#176381' : '#617483')
                .layoutWeight(1).textAlign(TextAlign.Center)
                .onClick(() => {
                  this.selectedTab = index;
                  if (index === 2) this.loadProgressTab();
                })
            }, (tab: string) => tab)
          }.width('100%').height(58).backgroundColor('#F2F7F8')
        }.width('100%').height('100%')
      }
    }.width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
