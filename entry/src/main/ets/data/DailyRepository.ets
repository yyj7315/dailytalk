import { common } from '@kit.AbilityKit';
import { relationalStore, preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { Level, PlacementWord, dailyNewWords } from '../service/placement';
import { WordProgress, Grade, reviewWord } from '../service/srs';
import { PlanLog, localDate } from '../service/plan';
import { nextMonthlyDue, CONSOLIDATE_MS } from '../service/monthly';
import { buildCustomResource } from '../service/custom';
import type { MonthlyReport } from '../service/report';

export interface WordRecord extends PlacementWord {
  phonetic: string;
  pos: string;
  spoken: boolean;
  bnc: number;
  frq: number;
  oxford: number;
  collins: number;
}

export interface ResourceRecord {
  id: string;
  title: string;
  provider: string;
  url: string;
  skill: string;
  levels: string[];
  minutes: number;
  steps: string[];
  role: string;
  reachability: string;
  custom: boolean;
  replaced?: boolean;
}

interface ResourceOverride {
  title: string;
  url: string;
  updatedAt: number;
}

export interface UserSettings {
  level: string;
  dailyMinutes: number;
  newWordsPerDay: number;
  startDate: string;
  nextMonthlyTestAt: number;
  recordConsentShown: boolean;
  reviewBoostUntil: number;
}

export interface PlacementReport {
  startedAt: number;
  levelBefore: string;
  levelSuggested: Level;
  vocabScore: number;
  quizCorrect: number;
  quizCount: number;
  externalLevel: string;
  knownWords: number;
}

export interface AssessmentRecord {
  type: string;
  finishedAt: number;
  levelBefore: string;
  levelSuggested: string;
  externalLevel: string;
  vocabScore: number;
  totalScore: number;
  suggestion: string;
  levelAfter: string;
}

const CREATE_SQL: string[] = [
  'CREATE TABLE IF NOT EXISTS words (id INTEGER PRIMARY KEY, word TEXT NOT NULL UNIQUE, phonetic TEXT, translation TEXT NOT NULL, pos TEXT, rank INTEGER NOT NULL, band INTEGER NOT NULL, spoken INTEGER NOT NULL, bnc INTEGER, frq INTEGER, oxford INTEGER, collins INTEGER)',
  'CREATE TABLE IF NOT EXISTS word_progress (wordId INTEGER PRIMARY KEY, status TEXT NOT NULL, stage INTEGER NOT NULL DEFAULT 0, ease REAL NOT NULL DEFAULT 2.5, dueAt INTEGER, lastReviewedAt INTEGER, reviewCount INTEGER NOT NULL DEFAULT 0, lapseCount INTEGER NOT NULL DEFAULT 0, firstLearnedAt INTEGER)',
  'CREATE TABLE IF NOT EXISTS study_log (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, skill TEXT NOT NULL, resourceId TEXT, itemId TEXT, plannedMinutes INTEGER, ratingType TEXT, ratingValue TEXT, note TEXT, completedAt INTEGER)',
  'CREATE TABLE IF NOT EXISTS assessments (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, startedAt INTEGER NOT NULL, finishedAt INTEGER NOT NULL, levelBefore TEXT, levelSuggested TEXT NOT NULL, vocabScore INTEGER NOT NULL, selfScoresJson TEXT, reportJson TEXT NOT NULL)',
  'CREATE TABLE IF NOT EXISTS bookmarks (resourceId TEXT PRIMARY KEY, createdAt INTEGER NOT NULL)',
  'CREATE TABLE IF NOT EXISTS link_reports (id INTEGER PRIMARY KEY AUTOINCREMENT, resourceId TEXT NOT NULL, reportedAt INTEGER NOT NULL)',
  'CREATE TABLE IF NOT EXISTS user_resources (id TEXT PRIMARY KEY, title TEXT NOT NULL, url TEXT NOT NULL, skill TEXT NOT NULL, createdAt INTEGER NOT NULL)',
  'CREATE TABLE IF NOT EXISTS hidden_resources (id TEXT PRIMARY KEY, hiddenAt INTEGER NOT NULL)',
  'CREATE TABLE IF NOT EXISTS resource_overrides (id TEXT PRIMARY KEY, title TEXT NOT NULL, url TEXT NOT NULL, updatedAt INTEGER NOT NULL)'
];

export class DailyRepository {
  private store: relationalStore.RdbStore | null = null;
  private prefs: preferences.Preferences | null = null;
  private words: WordRecord[] = [];
  private builtinResources: ResourceRecord[] = [];
  private customResources: ResourceRecord[] = [];
  private hiddenIds: Record<string, boolean> = {};
  private overrides: Record<string, ResourceOverride> = {};
  private resources: ResourceRecord[] = [];
  private settings: UserSettings = {
    level: '', dailyMinutes: 25, newWordsPerDay: 0, startDate: '',
    nextMonthlyTestAt: 0, recordConsentShown: false, reviewBoostUntil: 0
  };

  private readJson(context: common.UIAbilityContext, name: string): string {
    const bytes = context.resourceManager.getRawFileContentSync(name);
    return util.TextDecoder.create('utf-8').decodeToString(bytes);
  }

  async initialize(context: common.UIAbilityContext, onProgress: (count: number) => void): Promise<void> {
    this.store = await relationalStore.getRdbStore(context, {
      name: 'dailytalk.db', securityLevel: relationalStore.SecurityLevel.S1
    });
    for (const sql of CREATE_SQL) await this.store.executeSql(sql);
    this.prefs = await preferences.getPreferences(context, 'dailytalk_settings');
    this.settings = {
      level: await this.prefs.get('level', '') as string,
      dailyMinutes: await this.prefs.get('dailyMinutes', 25) as number,
      newWordsPerDay: await this.prefs.get('newWordsPerDay', 0) as number,
      startDate: await this.prefs.get('startDate', '') as string,
      nextMonthlyTestAt: await this.prefs.get('nextMonthlyTestAt', 0) as number,
      recordConsentShown: await this.prefs.get('recordConsentShown', false) as boolean,
      reviewBoostUntil: await this.prefs.get('reviewBoostUntil', 0) as number
    };
    this.words = JSON.parse(this.readJson(context, 'words.json')) as WordRecord[];
    this.builtinResources = JSON.parse(this.readJson(context, 'resources.json')) as ResourceRecord[];
    for (const item of this.builtinResources) {
      item.custom = false;
      item.replaced = false;
    }
    await this.loadResourceState();
    this.composeResources();
    const result = await this.store.querySql('SELECT COUNT(*) AS total FROM words');
    let existing = 0;
    if (result.goToFirstRow()) existing = result.getLong(result.getColumnIndex('total'));
    result.close();
    // Each statement commits one batch. Stable ids make retries safe after interruption.
    if (existing < this.words.length) {
      const batchSize: number = 50;
      for (let start = 0; start < this.words.length; start += batchSize) {
        const end: number = Math.min(start + batchSize, this.words.length);
        const rows: string[] = [];
        const values: relationalStore.ValueType[] = [];
        for (let index = start; index < end; index++) {
          const word: WordRecord = this.words[index];
          rows.push('(?,?,?,?,?,?,?,?,?,?,?,?)');
          values.push(word.rank, word.word, word.phonetic, word.translation, word.pos, word.rank,
            word.band, word.spoken ? 1 : 0, word.bnc, word.frq, word.oxford, word.collins);
        }
        await this.store.executeSql(
          'INSERT OR IGNORE INTO words (id,word,phonetic,translation,pos,rank,band,spoken,bnc,frq,oxford,collins) VALUES ' +
          rows.join(','), values);
        if (end % 100 === 0) onProgress(end);
      }
    }
    const check = await this.store.querySql('SELECT COUNT(*) AS total FROM words');
    let total = 0;
    if (check.goToFirstRow()) total = check.getLong(check.getColumnIndex('total'));
    check.close();
    console.info(`DailyTalk seed words in relationalStore: ${total}`);
    if (total < this.words.length) throw new Error(`Incomplete seed: ${total}/${this.words.length}`);
    onProgress(total);
  }

  getWords(): WordRecord[] { return this.words; }
  getResources(): ResourceRecord[] { return this.resources; }
  getSettings(): UserSettings { return this.settings; }

  private customRecord(id: string, title: string, url: string, skill: string): ResourceRecord {
    const base = buildCustomResource(id, title, url, skill);
    return {
      id: base.id, title: base.title, provider: base.provider, url: base.url, skill: base.skill,
      levels: base.levels, minutes: base.minutes, steps: base.steps, role: base.role,
      reachability: base.reachability, custom: base.custom
    };
  }

  private async loadResourceState(): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    this.customResources = [];
    this.hiddenIds = {};
    this.overrides = {};
    const customs = await this.store.querySql('SELECT id,title,url,skill,createdAt FROM user_resources ORDER BY createdAt, id');
    while (customs.goToNextRow()) {
      this.customResources.push(this.customRecord(
        customs.getString(customs.getColumnIndex('id')),
        customs.getString(customs.getColumnIndex('title')),
        customs.getString(customs.getColumnIndex('url')),
        customs.getString(customs.getColumnIndex('skill'))));
    }
    customs.close();
    const hidden = await this.store.querySql('SELECT id FROM hidden_resources');
    while (hidden.goToNextRow()) {
      this.hiddenIds[hidden.getString(hidden.getColumnIndex('id'))] = true;
    }
    hidden.close();
    const overrides = await this.store.querySql('SELECT id,title,url,updatedAt FROM resource_overrides');
    while (overrides.goToNextRow()) {
      const id = overrides.getString(overrides.getColumnIndex('id'));
      this.overrides[id] = {
        title: overrides.getString(overrides.getColumnIndex('title')),
        url: overrides.getString(overrides.getColumnIndex('url')),
        updatedAt: overrides.getLong(overrides.getColumnIndex('updatedAt'))
      };
    }
    overrides.close();
  }

  // Built-in resources are always rebuilt from the bundled list, then hidden
  // entries are skipped and replaced entries get the learner's name and link.
  private composeResources(): void {
    const list: ResourceRecord[] = [];
    for (const base of this.builtinResources) {
      if (this.hiddenIds[base.id]) continue;
      const item: ResourceRecord = {
        id: base.id, title: base.title, provider: base.provider, url: base.url,
        skill: base.skill, levels: base.levels.slice(), minutes: base.minutes,
        steps: base.steps.slice(), role: base.role, reachability: base.reachability,
        custom: false, replaced: false
      };
      const override = this.overrides[base.id];
      if (override) {
        item.title = override.title;
        item.url = override.url;
        item.provider = '我的替换';
        item.replaced = true;
      }
      list.push(item);
    }
    for (const item of this.customResources) list.push(item);
    this.resources = list;
  }

  getHiddenResourceCount(): number {
    return Object.keys(this.hiddenIds).length;
  }

  // Learner-added links stay on this device and only feed the same-skill
  // alternatives list; they never replace a built-in primary resource.
  async addCustomResource(title: string, url: string, skill: string, now: number = Date.now()): Promise<ResourceRecord> {
    if (!this.store) throw new Error('Storage unavailable');
    let id = 'custom-' + now.toString(36);
    let suffix = 1;
    while (this.resources.some((item) => item.id === id)) {
      suffix++;
      id = 'custom-' + now.toString(36) + '-' + suffix;
    }
    const record: ResourceRecord = this.customRecord(id, title, url, skill);
    await this.store.executeSql('INSERT INTO user_resources (id,title,url,skill,createdAt) VALUES (?,?,?,?,?)',
      [id, title, url, skill, now]);
    this.customResources.push(record);
    this.composeResources();
    return record;
  }

  async updateCustomResource(id: string, title: string, url: string): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    const existing = this.customResources.find((item) => item.id === id);
    if (!existing) throw new Error('Custom resource not found');
    await this.store.executeSql('UPDATE user_resources SET title=?, url=? WHERE id=?', [title, url, id]);
    const next: ResourceRecord[] = [];
    for (const item of this.customResources) {
      if (item.id === id) next.push(this.customRecord(item.id, title, url, item.skill));
      else next.push(item);
    }
    this.customResources = next;
    this.composeResources();
  }

  async deleteCustomResource(id: string): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    await this.store.executeSql('DELETE FROM user_resources WHERE id=?', [id]);
    this.customResources = this.customResources.filter((item) => item.id !== id);
    this.composeResources();
  }

  async replaceBuiltinResource(id: string, title: string, url: string, now: number = Date.now()): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    if (!this.builtinResources.some((item) => item.id === id)) throw new Error('Built-in resource not found');
    await this.store.executeSql('INSERT OR REPLACE INTO resource_overrides (id,title,url,updatedAt) VALUES (?,?,?,?)',
      [id, title, url, now]);
    const next: Record<string, ResourceOverride> = {};
    for (const key of Object.keys(this.overrides)) next[key] = this.overrides[key];
    next[id] = { title: title, url: url, updatedAt: now };
    this.overrides = next;
    this.composeResources();
  }

  async restoreBuiltinResource(id: string): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    await this.store.executeSql('DELETE FROM resource_overrides WHERE id=?', [id]);
    const next: Record<string, ResourceOverride> = {};
    for (const key of Object.keys(this.overrides)) {
      if (key !== id) next[key] = this.overrides[key];
    }
    this.overrides = next;
    this.composeResources();
  }

  async deleteBuiltinResource(id: string, now: number = Date.now()): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    if (!this.builtinResources.some((item) => item.id === id)) throw new Error('Built-in resource not found');
    await this.store.executeSql('INSERT OR REPLACE INTO hidden_resources (id,hiddenAt) VALUES (?,?)', [id, now]);
    const next: Record<string, boolean> = {};
    for (const key of Object.keys(this.hiddenIds)) next[key] = this.hiddenIds[key];
    next[id] = true;
    this.hiddenIds = next;
    this.composeResources();
  }

  async restoreHiddenResources(): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    await this.store.executeSql('DELETE FROM hidden_resources');
    this.hiddenIds = {};
    this.composeResources();
  }

  async saveDailyMinutes(minutes: number): Promise<void> {
    if (!this.prefs) throw new Error('Preferences unavailable');
    this.settings.dailyMinutes = minutes;
    await this.prefs.put('dailyMinutes', minutes);
    await this.prefs.flush();
  }

  async savePlacement(report: PlacementReport, selectedLevel: Level): Promise<void> {
    if (!this.prefs || !this.store) throw new Error('Storage unavailable');
    const now = Date.now();
    await this.store.executeSql(
      'INSERT INTO assessments (type,startedAt,finishedAt,levelBefore,levelSuggested,vocabScore,selfScoresJson,reportJson) VALUES (?,?,?,?,?,?,?,?)',
      ['placement', report.startedAt, now, report.levelBefore, report.levelSuggested,
        report.vocabScore, '', JSON.stringify(report)]);
    this.settings.level = selectedLevel;
    this.settings.newWordsPerDay = dailyNewWords(selectedLevel);
    if (!this.settings.startDate) this.settings.startDate = localDate(now);
    this.settings.nextMonthlyTestAt = nextMonthlyDue(now);
    // A fresh placement ends any earlier consolidation month.
    this.settings.reviewBoostUntil = 0;
    await this.prefs.put('level', selectedLevel);
    await this.prefs.put('newWordsPerDay', this.settings.newWordsPerDay);
    await this.prefs.put('startDate', this.settings.startDate);
    await this.prefs.put('nextMonthlyTestAt', this.settings.nextMonthlyTestAt);
    await this.prefs.put('reviewBoostUntil', 0);
    await this.prefs.flush();
  }

  async getProgress(): Promise<Record<string, WordProgress>> {
    if (!this.store) throw new Error('Storage unavailable');
    const result = await this.store.querySql('SELECT wordId,status,stage,ease,dueAt,reviewCount,lapseCount,firstLearnedAt FROM word_progress');
    const map: Record<string, WordProgress> = {};
    while (result.goToNextRow()) {
      const id = result.getLong(result.getColumnIndex('wordId'));
      const word = this.words.find((item) => item.rank === id);
      if (!word) continue;
      map[word.word] = {
        status: result.getString(result.getColumnIndex('status')),
        stage: result.getLong(result.getColumnIndex('stage')),
        ease: result.getDouble(result.getColumnIndex('ease')),
        dueAt: result.getLong(result.getColumnIndex('dueAt')),
        reviewCount: result.getLong(result.getColumnIndex('reviewCount')),
        lapseCount: result.getLong(result.getColumnIndex('lapseCount')),
        firstLearnedAt: result.getLong(result.getColumnIndex('firstLearnedAt'))
      };
    }
    result.close();
    return map;
  }

  async getLogs(): Promise<PlanLog[]> {
    if (!this.store) throw new Error('Storage unavailable');
    const result = await this.store.querySql('SELECT date,skill,resourceId,completedAt,ratingType,ratingValue,plannedMinutes FROM study_log ORDER BY completedAt');
    const logs: PlanLog[] = [];
    while (result.goToNextRow()) logs.push({
      date: result.getString(result.getColumnIndex('date')),
      skill: result.getString(result.getColumnIndex('skill')),
      resourceId: result.getString(result.getColumnIndex('resourceId')),
      completedAt: result.getLong(result.getColumnIndex('completedAt')),
      ratingType: result.getString(result.getColumnIndex('ratingType')),
      ratingValue: result.getString(result.getColumnIndex('ratingValue')),
      plannedMinutes: result.getLong(result.getColumnIndex('plannedMinutes'))
    });
    result.close();
    return logs;
  }

  async getLogsOn(date: string): Promise<PlanLog[]> {
    return (await this.getLogs()).filter((item) => item.date === date);
  }

  async getAssessments(): Promise<AssessmentRecord[]> {
    if (!this.store) throw new Error('Storage unavailable');
    const result = await this.store.querySql('SELECT type,finishedAt,levelBefore,levelSuggested,vocabScore,reportJson FROM assessments ORDER BY finishedAt DESC');
    const records: AssessmentRecord[] = [];
    while (result.goToNextRow()) {
      const kind = result.getString(result.getColumnIndex('type'));
      const raw = result.getString(result.getColumnIndex('reportJson'));
      let externalLevel = '';
      let totalScore = 0;
      let suggestion = '';
      let levelAfter = '';
      try {
        if (kind === 'monthly') {
          const report = JSON.parse(raw) as MonthlyReport;
          totalScore = report.totalScore;
          suggestion = report.suggestion;
          levelAfter = report.levelAfter;
        } else {
          const report = JSON.parse(raw) as PlacementReport;
          externalLevel = report.externalLevel ? report.externalLevel : '';
        }
      } catch (error) {
        console.error('Parse assessment report failed: ' + String(error));
      }
      records.push({
        type: kind,
        finishedAt: result.getLong(result.getColumnIndex('finishedAt')),
        levelBefore: result.getString(result.getColumnIndex('levelBefore')),
        levelSuggested: result.getString(result.getColumnIndex('levelSuggested')),
        externalLevel: externalLevel,
        vocabScore: result.getLong(result.getColumnIndex('vocabScore')),
        totalScore: totalScore,
        suggestion: suggestion,
        levelAfter: levelAfter
      });
    }
    result.close();
    return records;
  }

  async getMonthlyReports(): Promise<MonthlyReport[]> {
    if (!this.store) throw new Error('Storage unavailable');
    const result = await this.store.querySql('SELECT reportJson FROM assessments WHERE type=? ORDER BY finishedAt DESC', ['monthly']);
    const reports: MonthlyReport[] = [];
    while (result.goToNextRow()) {
      try {
        reports.push(JSON.parse(result.getString(result.getColumnIndex('reportJson'))) as MonthlyReport);
      } catch (error) {
        console.error('Parse monthly report failed: ' + String(error));
      }
    }
    result.close();
    return reports;
  }

  // Saves the monthly report, schedules the next check 30 days later and,
  // for a consolidation result, activates the 30-day new-word reduction.
  async saveMonthlyReport(report: MonthlyReport): Promise<void> {
    if (!this.prefs || !this.store) throw new Error('Storage unavailable');
    const self = JSON.stringify({ listening: report.listeningRating, reading: report.readingRating,
      fluency: report.fluency, vocabulary: report.vocabStars, intelligibility: report.intelligibility });
    await this.store.executeSql(
      'INSERT INTO assessments (type,startedAt,finishedAt,levelBefore,levelSuggested,vocabScore,selfScoresJson,reportJson) VALUES (?,?,?,?,?,?,?,?)',
      ['monthly', report.startedAt, report.finishedAt, report.levelBefore, report.suggestedLevel,
        report.vocabScore, self, JSON.stringify(report)]);
    this.settings.nextMonthlyTestAt = nextMonthlyDue(report.finishedAt);
    await this.prefs.put('nextMonthlyTestAt', this.settings.nextMonthlyTestAt);
    if (report.suggestion === 'consolidate') {
      this.settings.reviewBoostUntil = report.finishedAt + CONSOLIDATE_MS;
      await this.prefs.put('reviewBoostUntil', this.settings.reviewBoostUntil);
    }
    await this.prefs.flush();
  }

  async applyMonthlyUpgrade(finishedAt: number, level: Level): Promise<void> {
    if (!this.prefs || !this.store) throw new Error('Storage unavailable');
    this.settings.level = level;
    this.settings.newWordsPerDay = dailyNewWords(level);
    await this.prefs.put('level', level);
    await this.prefs.put('newWordsPerDay', this.settings.newWordsPerDay);
    await this.prefs.flush();
    const result = await this.store.querySql('SELECT reportJson FROM assessments WHERE type=? AND finishedAt=?', ['monthly', finishedAt]);
    let raw = '';
    if (result.goToFirstRow()) raw = result.getString(result.getColumnIndex('reportJson'));
    result.close();
    if (!raw) return;
    try {
      const report = JSON.parse(raw) as MonthlyReport;
      report.levelAfter = level;
      await this.store.executeSql('UPDATE assessments SET reportJson=? WHERE type=? AND finishedAt=?',
        [JSON.stringify(report), 'monthly', finishedAt]);
    } catch (error) {
      console.error('Update monthly report upgrade failed: ' + String(error));
    }
  }

  // Clears every learner record and resets settings; the seeded word list and
  // bundled resource index stay so the app is immediately usable again.
  async clearAllData(): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    for (const table of ['word_progress', 'study_log', 'assessments', 'bookmarks', 'link_reports',
      'user_resources', 'hidden_resources', 'resource_overrides']) {
      await this.store.executeSql('DELETE FROM ' + table);
    }
    this.customResources = [];
    this.hiddenIds = {};
    this.overrides = {};
    this.composeResources();
    if (this.prefs) {
      await this.prefs.clear();
      await this.prefs.flush();
    }
    this.settings = {
      level: '', dailyMinutes: 25, newWordsPerDay: 0, startDate: '',
      nextMonthlyTestAt: 0, recordConsentShown: false, reviewBoostUntil: 0
    };
  }

  async review(word: WordRecord, grade: Grade, old: WordProgress | null, now: number): Promise<WordProgress> {
    if (!this.store) throw new Error('Storage unavailable');
    const next = reviewWord(old, grade, now);
    await this.store.executeSql('INSERT OR REPLACE INTO word_progress (wordId,status,stage,ease,dueAt,lastReviewedAt,reviewCount,lapseCount,firstLearnedAt) VALUES (?,?,?,?,?,?,?,?,?)',
      [word.rank, next.status, next.stage, next.ease, next.dueAt, now, next.reviewCount,
        next.lapseCount, next.firstLearnedAt]);
    await this.log('vocab', '', String(word.rank), 0, 'grade', grade, '', now);
    return next;
  }

  async log(skill: string, resourceId: string, itemId: string, plannedMinutes: number,
    ratingType: string, ratingValue: string, note: string, now: number = Date.now()): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    await this.store.executeSql('INSERT INTO study_log (date,skill,resourceId,itemId,plannedMinutes,ratingType,ratingValue,note,completedAt) VALUES (?,?,?,?,?,?,?,?,?)',
      [localDate(now), skill, resourceId, itemId, plannedMinutes, ratingType, ratingValue, note, now]);
  }

  async getBookmarks(): Promise<string[]> {
    if (!this.store) throw new Error('Storage unavailable');
    const result = await this.store.querySql('SELECT resourceId FROM bookmarks');
    const values: string[] = [];
    while (result.goToNextRow()) values.push(result.getString(result.getColumnIndex('resourceId')));
    result.close();
    return values;
  }
  async setBookmark(id: string, saved: boolean): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    if (saved) await this.store.executeSql('INSERT OR IGNORE INTO bookmarks (resourceId,createdAt) VALUES (?,?)', [id, Date.now()]);
    else await this.store.executeSql('DELETE FROM bookmarks WHERE resourceId=?', [id]);
  }
  async reportLink(id: string): Promise<void> {
    if (!this.store) throw new Error('Storage unavailable');
    await this.store.executeSql('INSERT INTO link_reports (resourceId,reportedAt) VALUES (?,?)', [id, Date.now()]);
  }
}
