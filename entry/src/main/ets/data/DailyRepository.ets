import { common } from '@kit.AbilityKit';
import { relationalStore, preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { Level, PlacementWord, dailyNewWords } from '../service/placement';
import { WordProgress, Grade, reviewWord } from '../service/srs';
import { PlanLog, localDate } from '../service/plan';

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
}

export interface UserSettings {
  level: string;
  dailyMinutes: number;
  newWordsPerDay: number;
  startDate: string;
  nextMonthlyTestAt: number;
  recordConsentShown: boolean;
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
}

const CREATE_SQL: string[] = [
  'CREATE TABLE IF NOT EXISTS words (id INTEGER PRIMARY KEY, word TEXT NOT NULL UNIQUE, phonetic TEXT, translation TEXT NOT NULL, pos TEXT, rank INTEGER NOT NULL, band INTEGER NOT NULL, spoken INTEGER NOT NULL, bnc INTEGER, frq INTEGER, oxford INTEGER, collins INTEGER)',
  'CREATE TABLE IF NOT EXISTS word_progress (wordId INTEGER PRIMARY KEY, status TEXT NOT NULL, stage INTEGER NOT NULL DEFAULT 0, ease REAL NOT NULL DEFAULT 2.5, dueAt INTEGER, lastReviewedAt INTEGER, reviewCount INTEGER NOT NULL DEFAULT 0, lapseCount INTEGER NOT NULL DEFAULT 0, firstLearnedAt INTEGER)',
  'CREATE TABLE IF NOT EXISTS study_log (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, skill TEXT NOT NULL, resourceId TEXT, itemId TEXT, plannedMinutes INTEGER, ratingType TEXT, ratingValue TEXT, note TEXT, completedAt INTEGER)',
  'CREATE TABLE IF NOT EXISTS assessments (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, startedAt INTEGER NOT NULL, finishedAt INTEGER NOT NULL, levelBefore TEXT, levelSuggested TEXT NOT NULL, vocabScore INTEGER NOT NULL, selfScoresJson TEXT, reportJson TEXT NOT NULL)',
  'CREATE TABLE IF NOT EXISTS bookmarks (resourceId TEXT PRIMARY KEY, createdAt INTEGER NOT NULL)'
  ,'CREATE TABLE IF NOT EXISTS link_reports (id INTEGER PRIMARY KEY AUTOINCREMENT, resourceId TEXT NOT NULL, reportedAt INTEGER NOT NULL)'
];

export class DailyRepository {
  private store: relationalStore.RdbStore | null = null;
  private prefs: preferences.Preferences | null = null;
  private words: WordRecord[] = [];
  private resources: ResourceRecord[] = [];
  private settings: UserSettings = {
    level: '', dailyMinutes: 25, newWordsPerDay: 0, startDate: '',
    nextMonthlyTestAt: 0, recordConsentShown: false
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
      recordConsentShown: await this.prefs.get('recordConsentShown', false) as boolean
    };
    this.words = JSON.parse(this.readJson(context, 'words.json')) as WordRecord[];
    this.resources = JSON.parse(this.readJson(context, 'resources.json')) as ResourceRecord[];
    const result = await this.store.querySql('SELECT COUNT(*) AS total FROM words');
    let existing = 0;
    if (result.goToFirstRow()) existing = result.getLong(result.getColumnIndex('total'));
    result.close();
    // Every insert is asynchronous. The loading page remains responsive and a failed
    // import can safely resume on next launch because word ids are stable.
    if (existing < this.words.length) {
      for (let index = 0; index < this.words.length; index++) {
        const word = this.words[index];
        await this.store.executeSql(
          'INSERT OR IGNORE INTO words (id,word,phonetic,translation,pos,rank,band,spoken,bnc,frq,oxford,collins) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)',
          [word.rank, word.word, word.phonetic, word.translation, word.pos, word.rank,
            word.band, word.spoken ? 1 : 0, word.bnc, word.frq, word.oxford, word.collins]);
        if ((index + 1) % 100 === 0) onProgress(index + 1);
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
    if (!this.settings.startDate) this.settings.startDate = new Date(now).toISOString().slice(0, 10);
    this.settings.nextMonthlyTestAt = now + 30 * 86400000;
    await this.prefs.put('level', selectedLevel);
    await this.prefs.put('newWordsPerDay', this.settings.newWordsPerDay);
    await this.prefs.put('startDate', this.settings.startDate);
    await this.prefs.put('nextMonthlyTestAt', this.settings.nextMonthlyTestAt);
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
      let externalLevel = '';
      try {
        const report = JSON.parse(result.getString(result.getColumnIndex('reportJson'))) as PlacementReport;
        externalLevel = report.externalLevel ? report.externalLevel : '';
      } catch (error) {
        console.error('Parse assessment report failed: ' + String(error));
      }
      records.push({
        type: result.getString(result.getColumnIndex('type')),
        finishedAt: result.getLong(result.getColumnIndex('finishedAt')),
        levelBefore: result.getString(result.getColumnIndex('levelBefore')),
        levelSuggested: result.getString(result.getColumnIndex('levelSuggested')),
        externalLevel: externalLevel,
        vocabScore: result.getLong(result.getColumnIndex('vocabScore'))
      });
    }
    result.close();
    return records;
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
