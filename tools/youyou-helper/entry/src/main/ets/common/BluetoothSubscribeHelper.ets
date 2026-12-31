import { access, connection } from '@kit.ConnectivityKit';

export interface BluetoothSubscribeTarget {
  address: string;
  bluetoothOn: boolean;
  paired: boolean;
  message: string;
}

export class BluetoothSubscribeHelper {
  static async prepareTarget(enableIfNeeded: boolean): Promise<BluetoothSubscribeTarget> {
    let state: access.BluetoothState = BluetoothSubscribeHelper.safeGetState();
    if (state !== access.BluetoothState.STATE_ON && enableIfNeeded) {
      try {
        await access.enableBluetoothAsync();
      } catch (error) {
      }
      state = await BluetoothSubscribeHelper.waitForBluetoothOn();
    }

    if (state !== access.BluetoothState.STATE_ON) {
      if (state === access.BluetoothState.STATE_BLE_ON) {
        return {
          address: '',
          bluetoothOn: false,
          paired: false,
          message: '当前只开了低功耗蓝牙，请打开完整蓝牙。蓝牙需要保持开启'
        };
      }
      return {
        address: '',
        bluetoothOn: false,
        paired: false,
        message: '请打开手机蓝牙并保持开启。配对过的设备不必一直在线'
      };
    }

    const pairedAddresses: Array<string> = BluetoothSubscribeHelper.safeGetPairedDevices();
    if (pairedAddresses.length > 0 && pairedAddresses[0].length > 0) {
      return {
        address: pairedAddresses[0],
        bluetoothOn: true,
        paired: true,
        message: ''
      };
    }

    return {
      address: '',
      bluetoothOn: true,
      paired: false,
      message: '请先配对一次蓝牙设备，例如耳机、手表或音箱。配对后设备不必一直在线'
    };
  }

  private static safeGetState(): access.BluetoothState {
    try {
      return access.getState();
    } catch (error) {
      return access.BluetoothState.STATE_OFF;
    }
  }

  private static async waitForBluetoothOn(): Promise<access.BluetoothState> {
    for (let i = 0; i < 20; i++) {
      const state: access.BluetoothState = BluetoothSubscribeHelper.safeGetState();
      if (state === access.BluetoothState.STATE_ON) {
        return state;
      }
      await BluetoothSubscribeHelper.delay(250);
    }
    return BluetoothSubscribeHelper.safeGetState();
  }

  private static safeGetPairedDevices(): Array<string> {
    try {
      return connection.getPairedDevices();
    } catch (error) {
      return [];
    }
  }

  private static delay(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }
}
