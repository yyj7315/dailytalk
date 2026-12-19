import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { publishSharedText } from '../service/shareBus';

const SHARE_KEYS: string[] = ['ohos.extra.param.key.content', 'ohos.extra.param.key.shareContent',
  'content', 'text', 'ability.params.stream'];

export default class EntryAbility extends UIAbility {
  private sharedTextFrom(want: Want): string {
    const params = want.parameters;
    if (params) {
      for (const key of SHARE_KEYS) {
        const value = params[key];
        if (typeof value === 'string' && value.trim().length > 0) return value;
      }
    }
    if (want.uri && want.uri.indexOf('http') === 0) return want.uri;
    return '';
  }

  private handleWant(want: Want): void {
    try {
      const action = want.action ? want.action : '';
      const type = want.type ? want.type : '';
      // Only react to share / send intents so normal launcher starts stay quiet.
      if (action !== 'ohos.want.action.sendData' && type.indexOf('text/') !== 0) return;
      console.info('DailyTalk shared want action=' + action + ' type=' + type);
      const text = this.sharedTextFrom(want);
      if (text) publishSharedText(text);
      else console.warn('DailyTalk shared want has no text payload');
    } catch (error) {
      console.error('Handle shared want failed: ' + String(error));
    }
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.handleWant(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.handleWant(want);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (error: BusinessError) => {
      if (error.code) {
        console.error(`Failed to load Index: ${error.code} ${error.message}`);
      }
    });
  }
}
