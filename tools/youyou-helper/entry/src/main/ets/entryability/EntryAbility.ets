import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN: number = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'BtDemo', '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'BtDemo', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'BtDemo', '%{public}s', 'Ability onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'BtDemo', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err) ?? '');
        return;
      }
      hilog.info(DOMAIN, 'BtDemo', 'Succeeded in loading the content.');
      this.enableImmersiveLayout(windowStage);
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'BtDemo', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'BtDemo', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'BtDemo', '%{public}s', 'Ability onBackground');
  }

  private enableImmersiveLayout(windowStage: window.WindowStage): void {
    try {
      const mainWindow: window.Window = windowStage.getMainWindowSync();
      mainWindow.setWindowLayoutFullScreen(true).then(() => {
        return mainWindow.setWindowSystemBarProperties({
          statusBarColor: '#00000000',
          statusBarContentColor: '#FFFFFFFF',
          navigationBarColor: '#8E1016',
          navigationBarContentColor: '#FFFFFFFF'
        });
      }).catch((error: BusinessError) => {
        hilog.error(DOMAIN, 'BtDemo', 'Immersive layout failed: %{public}d %{public}s', error.code, error.message);
      });
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(DOMAIN, 'BtDemo', 'Get main window failed: %{public}d %{public}s', err.code, err.message);
    }
  }
}
