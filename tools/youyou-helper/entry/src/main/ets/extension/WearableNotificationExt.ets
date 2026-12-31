import { BusinessError } from '@kit.BasicServicesKit';
import { notificationExtensionSubscription, NotificationSubscriberExtensionAbility } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SoundAlertHelper } from '../common/SoundAlertHelper';

const DOMAIN: number = 0x0000;
const TAG: string = 'WearableNotificationExt';

export default class WearableNotificationExt extends NotificationSubscriberExtensionAbility {
  onReceiveMessage(data: notificationExtensionSubscription.NotificationInfo): void {
    const title: string = data.content?.title ?? '';
    const text: string = data.content?.text ?? '';
    const matched: boolean = WearableNotificationExt.isRedPacketNotice(title, text);
    hilog.info(DOMAIN, TAG,
      'onReceiveMessage bundle=%{public}s matched=%{public}s titleLen=%{public}d textLen=%{public}d',
      data.bundleName, matched ? 'true' : 'false', title.length, text.length);
    if (matched) {
      SoundAlertHelper.playAlert(this.context).catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'playAlert failed: %{public}d %{public}s', error.code, error.message);
      });
    }
  }

  onCancelMessages(hashCodes: Array<string>): void {
  }

  onDestroy(): void {
  }

  private static isRedPacketNotice(title: string, text: string): boolean {
    const content: string = `${title}\n${text}`;
    return content.includes('红包');
  }
}
