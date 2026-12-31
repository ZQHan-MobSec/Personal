import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { notificationExtensionSubscription } from '@kit.NotificationKit';
import { BluetoothSubscribeHelper, BluetoothSubscribeTarget } from '../common/BluetoothSubscribeHelper';
import {
  DEFAULT_ALERT_VOLUME,
  DEFAULT_CUSTOM_VOICE_ENABLED,
  SoundAlertHelper
} from '../common/SoundAlertHelper';

const BLUETOOTH_PERMISSION: Permissions = 'ohos.permission.ACCESS_BLUETOOTH';
const WECHAT_BUNDLE_NAME: string = 'com.tencent.wechat';
const VOLUME_SLIDER_MAX: number = 1000;

@Entry
@Component
struct Index {
  @State statusText: string = '正在准备后台守护';
  @State alertVolume: number = DEFAULT_ALERT_VOLUME;
  @State volumeSlider: number = DEFAULT_ALERT_VOLUME * VOLUME_SLIDER_MAX;
  @State useCustomVoice: boolean = DEFAULT_CUSTOM_VOICE_ENABLED;

  aboutToAppear(): void {
    this.initPage();
  }

  onPageShow(): void {
    this.resumeGuard();
  }

  private async resumeGuard(): Promise<void> {
    const subscribed: boolean = await this.silentSubscribe(true);
    if (subscribed) {
      await this.refreshGuardStatus();
    }
  }

  private async initPage(): Promise<void> {
    this.loadSavedSettings();
    const subscribed: boolean = await this.silentSubscribe(true);
    if (subscribed) {
      await this.refreshGuardStatus();
    }
  }

  private getAbilityContext(): common.UIAbilityContext | undefined {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return undefined;
    }
    return hostContext as common.UIAbilityContext;
  }

  private loadSavedSettings(): void {
    const context = this.getAbilityContext();
    const saved: number = SoundAlertHelper.readAlertVolume(context);
    this.alertVolume = saved;
    this.volumeSlider = Math.round(saved * VOLUME_SLIDER_MAX);
    this.useCustomVoice = SoundAlertHelper.readCustomVoiceEnabled(context);
  }

  private persistVolume(sliderValue: number): void {
    const volume: number = SoundAlertHelper.clampVolume(sliderValue / VOLUME_SLIDER_MAX);
    this.alertVolume = volume;
    this.volumeSlider = Math.round(volume * VOLUME_SLIDER_MAX);
    const context = this.getAbilityContext();
    if (context === undefined) {
      return;
    }
    try {
      SoundAlertHelper.saveAlertVolume(context, volume);
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `保存音量失败: ${err.code} ${err.message}`;
    }
  }

  private persistCustomVoice(enabled: boolean): void {
    this.useCustomVoice = enabled;
    const context = this.getAbilityContext();
    if (context === undefined) {
      return;
    }
    try {
      SoundAlertHelper.saveCustomVoiceEnabled(context, enabled);
      this.statusText = enabled ? '已开启个性化语音' : '已切换为默认提示音';
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `保存语音开关失败: ${err.code} ${err.message}`;
    }
  }

  private formatVolume(volume: number): string {
    const percent: number = SoundAlertHelper.clampVolume(volume) * 100;
    const rounded: number = Math.round(percent * 10) / 10;
    if (Math.abs(rounded - Math.round(rounded)) < 0.05) {
      return `${Math.round(rounded)}%`;
    }
    return `${rounded.toFixed(1)}%`;
  }

  private async requestBluetoothPermission(): Promise<boolean> {
    const context = this.getAbilityContext();
    if (context === undefined) {
      this.statusText = '无法获取应用上下文，不能申请蓝牙权限';
      return false;
    }
    const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const permissionList: Array<Permissions> = [BLUETOOTH_PERMISSION];
    try {
      const result = await atManager.requestPermissionsFromUser(context, permissionList);
      if (result.authResults.length > 0 &&
        result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        return true;
      }
      this.statusText = '未获得蓝牙权限，无法订阅本机通知';
      return false;
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `申请蓝牙权限失败: ${err.code} ${err.message}`;
      return false;
    }
  }

  private async silentSubscribe(enableBluetoothIfNeeded: boolean): Promise<boolean> {
    const granted = await this.requestBluetoothPermission();
    if (!granted) {
      return false;
    }
    const target: BluetoothSubscribeTarget = await BluetoothSubscribeHelper.prepareTarget(enableBluetoothIfNeeded);
    if (target.address.length === 0) {
      this.statusText = target.message;
      return false;
    }
    const infoItem: notificationExtensionSubscription.NotificationExtensionSubscriptionInfo = {
      addr: target.address,
      type: notificationExtensionSubscription.SubscribeType.BLUETOOTH
    };
    const info: Array<notificationExtensionSubscription.NotificationExtensionSubscriptionInfo> = [infoItem];
    try {
      await notificationExtensionSubscription.subscribe(info);
      return true;
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `静默订阅失败: ${err.code} ${err.message}`;
      return false;
    }
  }

  private async refreshGuardStatus(): Promise<void> {
    try {
      const target: BluetoothSubscribeTarget = await BluetoothSubscribeHelper.prepareTarget(false);
      if (!target.paired) {
        this.statusText = target.message;
        return;
      }
      const granted: boolean = await notificationExtensionSubscription.isUserGranted();
      if (!granted) {
        this.statusText = '还没打开通知授权，请点下方按钮，并允许获取本机通知';
        return;
      }
      const bundles = await notificationExtensionSubscription.getUserGrantedEnabledBundles();
      let wechatEnabled: boolean = false;
      for (let i = 0; i < bundles.length; i++) {
        if (bundles[i].bundleName === WECHAT_BUNDLE_NAME) {
          wechatEnabled = true;
          break;
        }
      }
      if (!wechatEnabled) {
        this.statusText = '已授权通知，但还没勾选微信，请在授权页打开微信';
        return;
      }
      this.statusText = '后台守护已就绪，红包来了就会响';
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `检查通知授权失败: ${err.code} ${err.message}`;
    }
  }

  private async enableRedPacketAlert(): Promise<void> {
    const context = this.getAbilityContext();
    if (context === undefined) {
      this.statusText = '无法获取应用上下文，不能打开授权页';
      return;
    }
    const subscribed: boolean = await this.silentSubscribe(true);
    if (!subscribed) {
      return;
    }
    try {
      await notificationExtensionSubscription.openSubscriptionSettings(context);
      this.statusText = '请打开“允许获取本机通知”，并勾选微信';
      await this.refreshGuardStatus();
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `打开授权页失败: ${err.code} ${err.message}`;
    }
  }

  private async previewAlertSound(): Promise<void> {
    const context = this.getAbilityContext();
    try {
      this.statusText = this.useCustomVoice ? '正在试听个性化语音' : '正在试听默认提示音';
      await SoundAlertHelper.playAlert(context);
      await this.refreshGuardStatus();
    } catch (error) {
      const err = error as BusinessError;
      this.statusText = `试听失败: ${err.code} ${err.message}`;
    }
  }

  build() {
    Column() {
      Row() {
        Row()
          .width(42)
          .height(1.5)
          .linearGradient({
            angle: 90,
            colors: [['#00F6C453', 0.0], ['#F6C453', 1.0]]
          })
        Text('◆')
          .fontSize(8)
          .fontColor('#F6C453')
          .margin({ left: 8, right: 10 })
        Text('恭喜发财')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFE08A')
          .letterSpacing(10)
          .textShadow({
            radius: 10,
            color: '#88F6C453',
            offsetX: 0,
            offsetY: 1
          })
        Text('◆')
          .fontSize(8)
          .fontColor('#F6C453')
          .margin({ left: 10, right: 8 })
        Row()
          .width(42)
          .height(1.5)
          .linearGradient({
            angle: 90,
            colors: [['#F6C453', 0.0], ['#00F6C453', 1.0]]
          })
      }
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 12 })

      Text('悠悠助你抢大包')
        .fontSize(30)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFE9A8')
        .width('100%')
        .textAlign(TextAlign.Center)
        .textShadow({
          radius: 8,
          color: '#55F6C453',
          offsetX: 0,
          offsetY: 1
        })

      Row()
        .width(56)
        .height(2)
        .margin({ top: 10, bottom: 8 })
        .borderRadius(1)
        .linearGradient({
          angle: 90,
          colors: [['#00F6C453', 0.0], ['#F6C453', 0.5], ['#00F6C453', 1.0]]
        })

      Text('收到红包，马上播报')
        .fontSize(14)
        .fontColor('#F3C98A')
        .letterSpacing(1)
        .margin({ bottom: 22 })

      Column() {
        Row() {
          Text('提示音量')
            .fontSize(16)
            .fontColor('#8C1B1B')
            .fontWeight(FontWeight.Medium)
          Blank()
          Text(this.formatVolume(this.alertVolume))
            .fontSize(16)
            .fontColor('#C4161C')
            .fontWeight(FontWeight.Bold)
        }
        .width('100%')
        .margin({ bottom: 8 })

        Slider({
          value: this.volumeSlider,
          min: 0,
          max: VOLUME_SLIDER_MAX,
          step: 1,
          style: SliderStyle.InSet
        })
          .width('100%')
          .selectedColor('#D4141A')
          .trackColor('#F3D2A0')
          .blockColor('#F6C453')
          .onChange((value: number) => {
            this.persistVolume(value);
          })

        Text('可用手机音量键调节，也可在这里微调。默认 5%')
          .fontSize(12)
          .fontColor('#A15A32')
          .width('100%')
          .margin({ top: 8 })
      }
      .width('100%')
      .padding(18)
      .backgroundColor('#FFF6E4')
      .borderRadius(20)
      .border({ width: 1, color: '#F0C56A' })
      .shadow({
        radius: 14,
        color: '#33000000',
        offsetX: 0,
        offsetY: 4
      })
      .margin({ bottom: 14 })

      Column() {
        Row() {
          Column() {
            Text('个性化语音')
              .fontSize(16)
              .fontColor('#8C1B1B')
              .fontWeight(FontWeight.Medium)
              .width('100%')
            Text(this.useCustomVoice ? '当前播放红包语音' : '当前播放默认提示音')
              .fontSize(12)
              .fontColor('#A15A32')
              .width('100%')
              .margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Toggle({ type: ToggleType.Switch, isOn: this.useCustomVoice })
            .selectedColor('#C4161C')
            .switchPointColor('#FFF4DC')
            .onChange((isOn: boolean) => {
              this.persistCustomVoice(isOn);
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding(18)
      .backgroundColor('#FFF6E4')
      .borderRadius(20)
      .border({ width: 1, color: '#F0C56A' })
      .shadow({
        radius: 14,
        color: '#33000000',
        offsetX: 0,
        offsetY: 4
      })
      .margin({ bottom: 18 })

      Button('一键开启红包语音提醒')
        .width('100%')
        .height(56)
        .fontSize(18)
        .fontColor('#8C1B1B')
        .fontWeight(FontWeight.Bold)
        .borderRadius(28)
        .linearGradient({
          angle: 90,
          colors: [['#F8D57A', 0.0], ['#F6C453', 0.55], ['#E8B43A', 1.0]]
        })
        .shadow({
          radius: 10,
          color: '#44F6C453',
          offsetX: 0,
          offsetY: 3
        })
        .margin({ bottom: 14 })
        .onClick(() => {
          this.enableRedPacketAlert();
        })

      Button('试听红包提示音')
        .width('100%')
        .height(56)
        .fontSize(18)
        .fontColor('#FFF4DC')
        .borderRadius(28)
        .backgroundColor('#B31217')
        .border({ width: 1.5, color: '#F6C453' })
        .onClick(() => {
          this.previewAlertSound();
        })

      Blank()
        .layoutWeight(1)

      Text(this.statusText)
        .fontSize(13)
        .fontColor('#FFE9A8')
        .textAlign(TextAlign.Center)
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .backgroundColor('#33FFE9A8')
        .borderRadius(16)
        .margin({ bottom: 4 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 24, right: 24, top: 96, bottom: 28 })
    .justifyContent(FlexAlign.Start)
    .alignItems(HorizontalAlign.Center)
    .linearGradient({
      angle: 180,
      colors: [['#7A0B12', 0.0], ['#C4161C', 0.48], ['#8E1016', 1.0]]
    })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
