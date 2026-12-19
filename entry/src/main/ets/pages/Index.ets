import { common } from '@kit.AbilityKit';
import { DailyRepository, PlacementReport, ResourceRecord } from '../data/DailyRepository';
import { Level, PlacementWord, QuizQuestion, samplePlacement, estimateVocabulary,
  levelFromVocabulary, makeQuiz, finalLevel, dailyNewWords } from '../service/placement';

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
  private tabs: string[] = ['今日', '资源', '进度', '我的'];

  aboutToAppear(): void { this.load(); }

  private async load(): Promise<void> {
    try {
      await this.repo.initialize(getContext(this) as common.UIAbilityContext,
        (count: number) => { this.loadedCount = count; });
      const settings = this.repo.getSettings();
      this.dailyMinutes = settings.dailyMinutes;
      this.currentLevel = settings.level;
      this.resources = this.repo.getResources();
      this.phase = settings.level ? 'home' : 'welcome';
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
      this.selectedTab = 0;
      this.phase = 'home';
    } catch (error) {
      this.errorText = String(error);
      this.phase = 'error';
    }
  }

  private async openUrl(url: string): Promise<void> {
    try {
      await (getContext(this) as common.UIAbilityContext).openLink(url,
        { appLinkingOnly: false });
    } catch (error) { console.error('Open link failed: ' + String(error)); }
  }

  private openPlacement(id: string): void {
    const links = this.resources.filter((item) => item.id === id &&
      item.reachability === 'reachable');
    if (links.length) this.openUrl(links[0].url);
  }

  @Builder
  private heading(title: string, detail: string) {
    Column({ space: 8 }) {
      Text(title).fontSize(30).fontWeight(FontWeight.Bold).fontColor('#18364A')
      Text(detail).fontSize(16).fontColor('#617483')
    }.width('100%').alignItems(HorizontalAlign.Start)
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
      } else if (this.phase === 'about') {
        Scroll() {
          Column({ space: 18 }) {
            this.heading('关于与来源', '日常英语 · DailyTalk')
            Text('纯本地学习辅助工具。进度保存在本机，不需账号，不上传个人数据。')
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
                this.heading('今日', '你的学习起点')
                Text('当前级别  ' + this.currentLevel).fontSize(24)
                  .fontWeight(FontWeight.Bold).fontColor('#176381')
                Text('每日时长  ' + this.dailyMinutes + ' 分钟').fontSize(18)
                Text('今日计划  ' + dailyNewWords(this.currentLevel as Level) +
                  ' 个新词 · 听力 · 口语 · 阅读').fontSize(17).lineHeight(27)
                Text('本地词库  ' + this.loadedCount + ' 词').fontSize(15).fontColor('#617483')
                Text('M1 骨架已就绪。每日任务将在下一阶段开放。')
                  .fontSize(16).fontColor('#617483').margin({ top: 24 })
              } else if (this.selectedTab === 1) {
                this.heading('资源', '第三方内容在系统浏览器打开')
                ForEach(this.resources, (item: ResourceRecord) => {
                  Column({ space: 5 }) {
                    Text(item.title).fontSize(17).fontColor('#18364A')
                    Text(item.provider + ' · ' + item.skill + ' · ' + item.reachability)
                      .fontSize(13).fontColor('#617483')
                  }.padding(15).width('100%').alignItems(HorizontalAlign.Start)
                    .backgroundColor('#F2F7F8').borderRadius(12)
                    .onClick(() => {
                      if (item.reachability === 'reachable') this.openUrl(item.url);
                    })
                }, (item: ResourceRecord) => item.id)
              } else if (this.selectedTab === 2) {
                this.heading('进度', '学习记录与统计将在下一阶段开放')
              } else {
                this.heading('我的', '本地学习设置')
                Text('当前级别  ' + this.currentLevel).fontSize(21).fontColor('#176381')
                Text('每日时长  ' + this.dailyMinutes + ' 分钟').fontSize(18)
                Button('重新定级').width('100%').height(52).margin({ top: 22 })
                  .backgroundColor('#176381').onClick(() => { this.beginPlacement(); })
                Button('关于 / 开源与来源声明').width('100%').height(52)
                  .fontColor('#176381').backgroundColor('#E8F4F7')
                  .onClick(() => { this.phase = 'about'; })
              }
            }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1)
          Row() {
            ForEach(this.tabs, (tab: string, index: number) => {
              Text(tab).fontSize(16).fontColor(this.selectedTab === index ? '#176381' : '#617483')
                .layoutWeight(1).textAlign(TextAlign.Center)
                .onClick(() => { this.selectedTab = index; })
            }, (tab: string) => tab)
          }.width('100%').height(58).backgroundColor('#F2F7F8')
        }.width('100%').height('100%')
      }
    }.width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
