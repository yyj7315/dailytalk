import { common } from '@kit.AbilityKit';
import { relationalStore, preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { Level, PlacementWord, dailyNewWords } from '../service/placement';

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

const CREATE_SQL: string[] = [
  'CREATE TABLE IF NOT EXISTS words (id INTEGER PRIMARY KEY, word TEXT NOT NULL UNIQUE, phonetic TEXT, translation TEXT NOT NULL, pos TEXT, rank INTEGER NOT NULL, band INTEGER NOT NULL, spoken INTEGER NOT NULL, bnc INTEGER, frq INTEGER, oxford INTEGER, collins INTEGER)',
  'CREATE TABLE IF NOT EXISTS word_progress (wordId INTEGER PRIMARY KEY, status TEXT NOT NULL, stage INTEGER NOT NULL DEFAULT 0, ease REAL NOT NULL DEFAULT 2.5, dueAt INTEGER, lastReviewedAt INTEGER, reviewCount INTEGER NOT NULL DEFAULT 0, lapseCount INTEGER NOT NULL DEFAULT 0, firstLearnedAt INTEGER)',
  'CREATE TABLE IF NOT EXISTS study_log (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, skill TEXT NOT NULL, resourceId TEXT, itemId TEXT, plannedMinutes INTEGER, ratingType TEXT, ratingValue TEXT, note TEXT, completedAt INTEGER)',
  'CREATE TABLE IF NOT EXISTS assessments (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, startedAt INTEGER NOT NULL, finishedAt INTEGER NOT NULL, levelBefore TEXT, levelSuggested TEXT NOT NULL, vocabScore INTEGER NOT NULL, selfScoresJson TEXT, reportJson TEXT NOT NULL)',
  'CREATE TABLE IF NOT EXISTS bookmarks (resourceId TEXT PRIMARY KEY, createdAt INTEGER NOT NULL)'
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
}
