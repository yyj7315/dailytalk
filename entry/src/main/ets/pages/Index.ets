@Entry
@Component
struct Index {
  @State selectedTab: number = 0;
  private tabs: string[] = ['今日', '资源', '进度', '我的'];

  build() {
    Column() {
      Column({ space: 14 }) {
        Text('日常英语')
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
        Text('DailyTalk')
          .fontSize(18)
        Text('M0 · 立项准备')
          .fontSize(16)
          .fontColor('#526077')
        Text(this.tabs[this.selectedTab] + ' · 占位页')
          .fontSize(22)
          .margin({ top: 32 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)

      Row() {
        ForEach(this.tabs, (tab: string, index: number) => {
          Text(tab)
            .fontSize(16)
            .fontColor(this.selectedTab === index ? '#185ABD' : '#687588')
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .onClick(() => { this.selectedTab = index; })
        }, (tab: string) => tab)
      }
      .width('100%')
      .height(56)
      .backgroundColor('#F4F7FA')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}
