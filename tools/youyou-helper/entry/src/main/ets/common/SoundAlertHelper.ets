import { common } from '@kit.AbilityKit';
import { audio } from '@kit.AudioKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { media } from '@kit.MediaKit';

const ALERT_RAW_FILE: string = 'redpacket_alert.mp3';
const VOLUME_FILE_NAME: string = 'alert_volume.txt';
const VOLUME_BOOST_FLAG_NAME: string = 'alert_volume_x10.txt';
const CUSTOM_VOICE_FILE_NAME: string = 'alert_custom_voice.txt';
const SAMPLE_RATE: number = 44100;
const ALERT_DURATION_MS: number = 1500;
const VOLUME_BOOST: number = 10;
export const DEFAULT_ALERT_VOLUME: number = 0.05;
export const MIN_ALERT_VOLUME: number = 0;
export const MAX_ALERT_VOLUME: number = 1;
export const DEFAULT_CUSTOM_VOICE_ENABLED: boolean = true;

export class SoundAlertHelper {
  private static playing: boolean = false;

  static clampVolume(volume: number): number {
    if (volume < MIN_ALERT_VOLUME) {
      return MIN_ALERT_VOLUME;
    }
    if (volume > MAX_ALERT_VOLUME) {
      return MAX_ALERT_VOLUME;
    }
    return volume;
  }

  static readAlertVolume(context?: common.Context): number {
    if (context === undefined) {
      return DEFAULT_ALERT_VOLUME;
    }
    const filePath: string = `${context.filesDir}/${VOLUME_FILE_NAME}`;
    try {
      if (!fs.accessSync(filePath)) {
        SoundAlertHelper.markVolumeBoostApplied(context);
        return DEFAULT_ALERT_VOLUME;
      }
      const raw: string = fs.readTextSync(filePath).trim();
      const parsed: number = Number.parseFloat(raw);
      if (Number.isNaN(parsed)) {
        SoundAlertHelper.markVolumeBoostApplied(context);
        return DEFAULT_ALERT_VOLUME;
      }
      const saved: number = SoundAlertHelper.clampVolume(parsed);
      if (SoundAlertHelper.isVolumeBoostApplied(context)) {
        return saved;
      }
      const boosted: number = SoundAlertHelper.clampVolume(saved * VOLUME_BOOST);
      SoundAlertHelper.saveAlertVolume(context, boosted);
      SoundAlertHelper.markVolumeBoostApplied(context);
      return boosted;
    } catch (error) {
      return DEFAULT_ALERT_VOLUME;
    }
  }

  static saveAlertVolume(context: common.Context, volume: number): void {
    const filePath: string = `${context.filesDir}/${VOLUME_FILE_NAME}`;
    const safeVolume: number = SoundAlertHelper.clampVolume(volume);
    const file = fs.openSync(filePath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, safeVolume.toFixed(3));
    } finally {
      fs.closeSync(file);
    }
    SoundAlertHelper.markVolumeBoostApplied(context);
  }

  static readCustomVoiceEnabled(context?: common.Context): boolean {
    if (context === undefined) {
      return DEFAULT_CUSTOM_VOICE_ENABLED;
    }
    const filePath: string = `${context.filesDir}/${CUSTOM_VOICE_FILE_NAME}`;
    try {
      if (!fs.accessSync(filePath)) {
        return DEFAULT_CUSTOM_VOICE_ENABLED;
      }
      const raw: string = fs.readTextSync(filePath).trim();
      if (raw === '0') {
        return false;
      }
      if (raw === '1') {
        return true;
      }
      return DEFAULT_CUSTOM_VOICE_ENABLED;
    } catch (error) {
      return DEFAULT_CUSTOM_VOICE_ENABLED;
    }
  }

  static saveCustomVoiceEnabled(context: common.Context, enabled: boolean): void {
    const filePath: string = `${context.filesDir}/${CUSTOM_VOICE_FILE_NAME}`;
    const file = fs.openSync(filePath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, enabled ? '1' : '0');
    } finally {
      fs.closeSync(file);
    }
  }

  static async playAlert(context?: common.Context): Promise<void> {
    if (SoundAlertHelper.playing) {
      return;
    }
    SoundAlertHelper.playing = true;
    let sessionActivated: boolean = false;
    try {
      const volume: number = SoundAlertHelper.readAlertVolume(context);
      const usage: audio.StreamUsage = audio.StreamUsage.STREAM_USAGE_ALARM;
      sessionActivated = await SoundAlertHelper.activateExclusiveAudioSession();
      const useCustomVoice: boolean = SoundAlertHelper.readCustomVoiceEnabled(context);
      if (useCustomVoice && context !== undefined) {
        const playedCustom: boolean = await SoundAlertHelper.tryPlayRawFile(context, volume, usage);
        if (playedCustom) {
          return;
        }
      }
      await SoundAlertHelper.playSynthesizedDingDong(volume, usage);
    } finally {
      if (sessionActivated) {
        await SoundAlertHelper.deactivateExclusiveAudioSession();
      }
      SoundAlertHelper.playing = false;
    }
  }

  private static isVolumeBoostApplied(context: common.Context): boolean {
    const flagPath: string = `${context.filesDir}/${VOLUME_BOOST_FLAG_NAME}`;
    try {
      return fs.accessSync(flagPath);
    } catch (error) {
      return false;
    }
  }

  private static markVolumeBoostApplied(context: common.Context): void {
    const flagPath: string = `${context.filesDir}/${VOLUME_BOOST_FLAG_NAME}`;
    try {
      if (fs.accessSync(flagPath)) {
        return;
      }
      const file = fs.openSync(flagPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, '1');
      } finally {
        fs.closeSync(file);
      }
    } catch (error) {
    }
  }

  private static async activateExclusiveAudioSession(): Promise<boolean> {
    try {
      const sessionManager: audio.AudioSessionManager = audio.getAudioManager().getSessionManager();
      const strategy: audio.AudioSessionStrategy = {
        concurrencyMode: audio.AudioConcurrencyMode.CONCURRENCY_PAUSE_OTHERS
      };
      await sessionManager.activateAudioSession(strategy);
      return true;
    } catch (error) {
      return false;
    }
  }

  private static async deactivateExclusiveAudioSession(): Promise<void> {
    try {
      const sessionManager: audio.AudioSessionManager = audio.getAudioManager().getSessionManager();
      if (sessionManager.isAudioSessionActivated()) {
        await sessionManager.deactivateAudioSession();
      }
    } catch (error) {
    }
  }

  private static async tryPlayRawFile(context: common.Context, volume: number,
    usage: audio.StreamUsage): Promise<boolean> {
    let rawOpened: boolean = false;
    let player: media.AVPlayer | null = null;
    try {
      const rawFd = context.resourceManager.getRawFdSync(ALERT_RAW_FILE);
      rawOpened = true;
      player = await media.createAVPlayer();
      await SoundAlertHelper.playAvPlayer(player, rawFd.fd, rawFd.offset, rawFd.length, volume, usage);
      return true;
    } catch (error) {
      return false;
    } finally {
      if (player !== null) {
        try {
          await player.release();
        } catch (releaseError) {
        }
      }
      if (rawOpened) {
        try {
          context.resourceManager.closeRawFdSync(ALERT_RAW_FILE);
        } catch (closeError) {
        }
      }
    }
  }

  private static playAvPlayer(player: media.AVPlayer, fd: number, offset: number, length: number,
    volume: number, usage: audio.StreamUsage): Promise<void> {
    return new Promise<void>((resolve: () => void, reject: (reason: Error) => void) => {
      let settled: boolean = false;
      const finishOk = (): void => {
        if (!settled) {
          settled = true;
          resolve();
        }
      };
      const finishFail = (message: string): void => {
        if (!settled) {
          settled = true;
          reject(new Error(message));
        }
      };

      player.on('error', (err: BusinessError) => {
        finishFail(`AVPlayer error: ${err.code} ${err.message}`);
      });
      player.on('stateChange', (state: string) => {
        if (state === 'initialized') {
          const rendererInfo: audio.AudioRendererInfo = {
            usage: usage,
            rendererFlags: 0
          };
          player.audioRendererInfo = rendererInfo;
          player.prepare().catch((prepareError: BusinessError) => {
            finishFail(`AVPlayer prepare failed: ${prepareError.code} ${prepareError.message}`);
          });
        } else if (state === 'prepared') {
          player.audioInterruptMode = audio.InterruptMode.INDEPENDENT_MODE;
          player.setVolume(volume);
          player.play().catch((playError: BusinessError) => {
            finishFail(`AVPlayer play failed: ${playError.code} ${playError.message}`);
          });
        } else if (state === 'completed') {
          finishOk();
        }
      });

      const fdSrc: media.AVFileDescriptor = {
        fd: fd,
        offset: offset,
        length: length
      };
      player.fdSrc = fdSrc;

      setTimeout(() => {
        finishFail('AVPlayer playback timeout');
      }, 15000);
    });
  }

  private static async playSynthesizedDingDong(volume: number, usage: audio.StreamUsage): Promise<void> {
    const pcmBuffer: ArrayBuffer = SoundAlertHelper.buildDingDongPcm();
    const streamInfo: audio.AudioStreamInfo = {
      samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_44100,
      channels: audio.AudioChannel.CHANNEL_1,
      sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
      encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW
    };
    const rendererInfo: audio.AudioRendererInfo = {
      usage: usage,
      rendererFlags: 0
    };
    const options: audio.AudioRendererOptions = {
      streamInfo: streamInfo,
      rendererInfo: rendererInfo
    };

    const renderer: audio.AudioRenderer = await audio.createAudioRenderer(options);
    let offset: number = 0;
    const pcmBytes: Uint8Array = new Uint8Array(pcmBuffer);
    renderer.on('writeData', (data: ArrayBuffer) => {
      const dest: Uint8Array = new Uint8Array(data);
      const remain: number = pcmBytes.length - offset;
      const copyLength: number = remain > dest.length ? dest.length : remain;
      for (let i = 0; i < copyLength; i++) {
        dest[i] = pcmBytes[offset + i];
      }
      for (let i = copyLength; i < dest.length; i++) {
        dest[i] = 0;
      }
      offset += copyLength;
      return audio.AudioDataCallbackResult.VALID;
    });

    try {
      await renderer.setInterruptMode(audio.InterruptMode.INDEPENDENT_MODE);
      await renderer.setVolume(volume);
      await renderer.start();
      await SoundAlertHelper.delay(ALERT_DURATION_MS + 200);
      await renderer.stop();
    } finally {
      try {
        renderer.off('writeData');
      } catch (offError) {
      }
      await renderer.release();
    }
  }

  private static buildDingDongPcm(): ArrayBuffer {
    const totalSamples: number = Math.floor(SAMPLE_RATE * ALERT_DURATION_MS / 1000);
    const samples: Int16Array = new Int16Array(totalSamples);
    SoundAlertHelper.fillTone(samples, 0, 420, 988, 0.95);
    SoundAlertHelper.fillTone(samples, 520, 980, 784, 0.90);
    return samples.buffer;
  }

  private static fillTone(samples: Int16Array, startMs: number, endMs: number, frequency: number,
    amplitude: number): void {
    const startIndex: number = Math.floor(SAMPLE_RATE * startMs / 1000);
    const endIndex: number = Math.floor(SAMPLE_RATE * endMs / 1000);
    const fadeSamples: number = Math.floor(SAMPLE_RATE * 0.02);
    for (let i = startIndex; i < endIndex && i < samples.length; i++) {
      const localIndex: number = i - startIndex;
      const remain: number = endIndex - i;
      let envelope: number = 1.0;
      if (localIndex < fadeSamples) {
        envelope = localIndex / fadeSamples;
      } else if (remain < fadeSamples) {
        envelope = remain / fadeSamples;
      }
      const value: number = Math.sin(2 * Math.PI * frequency * i / SAMPLE_RATE) * amplitude * envelope;
      samples[i] = Math.floor(value * 32767);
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
