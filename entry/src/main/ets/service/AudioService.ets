import { common, abilityAccessCtrl } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';
import { fileIo } from '@kit.CoreFileKit';
import { textToSpeech } from '@kit.CoreSpeechKit';
import { BusinessError } from '@kit.BasicServicesKit';

const TTS_LANGUAGE = 'en-US';
const TTS_PERSON = 8;
const TTS_STYLE = 'interaction-broadcast';
const VOICE_DOWNLOAD_TIMEOUT_MS = 120000;
const VOICE_ALREADY_DOWNLOADED = 1002300010;

export type TtsInitState = 'downloading' | 'ready' | 'failed';

export class AudioService {
  private engine: textToSpeech.TextToSpeechEngine | null = null;
  private recorder: media.AVRecorder | null = null;
  private player: media.AVPlayer | null = null;
  private recordingFile: string = '';
  private fd: number = -1;
  private playbackFd: number = -1;
  private ttsFailure: (() => void) | null = null;
  private ttsPending: Promise<boolean> | null = null;

  async initTts(onFailure: () => void, onState?: (state: TtsInitState) => void): Promise<boolean> {
    this.ttsFailure = onFailure;
    if (this.engine) {
      if (onState) onState('ready');
      return true;
    }
    if (this.ttsPending) return this.ttsPending;
    this.ttsPending = this.setupTts(onState);
    try {
      return await this.ttsPending;
    } finally {
      this.ttsPending = null;
    }
  }
  private async setupTts(onState?: (state: TtsInitState) => void): Promise<boolean> {
    try {
      const voiceReady = await this.ensureEnglishVoice(onState);
      if (!voiceReady) {
        console.error('DailyTalk offline TTS unavailable: English voice person 8 not installed');
        if (onState) onState('failed');
        if (this.ttsFailure) this.ttsFailure();
        return false;
      }
      this.engine = await textToSpeech.createEngine({ language: TTS_LANGUAGE, person: TTS_PERSON, online: 1 });
      this.engine.setListener({
        onStart: () => {}, onComplete: () => {}, onStop: () => {},
        onError: (_id: string, code: number, message: string) => {
          console.error(`DailyTalk TTS error ${code}: ${message}`);
          if (this.ttsFailure) this.ttsFailure();
        }
      });
      if (onState) onState('ready');
      return true;
    } catch (error) {
      console.error('DailyTalk offline TTS unavailable: ' + String(error));
      if (onState) onState('failed');
      if (this.ttsFailure) this.ttsFailure();
      return false;
    }
  }
  private async ensureEnglishVoice(onState?: (state: TtsInitState) => void): Promise<boolean> {
    const voices = await textToSpeech.listVoices({ requestId: 'dtvoices' + Date.now(), online: 1 });
    let target: textToSpeech.VoiceInfo | null = null;
    for (const voice of voices) {
      const normalized = voice.language.replace('_', '-').toLowerCase();
      if (voice.person === TTS_PERSON && normalized === 'en-us') {
        target = voice;
        break;
      }
    }
    if (!target) {
      console.error('DailyTalk TTS voice person 8 not in listVoices: ' + JSON.stringify(voices));
      return false;
    }
    console.info(`DailyTalk TTS voice person 8: language=${target.language} status=${target.status}`);
    if (target.status === 'INSTALLED') return true;
    if (target.status === 'EOM') {
      console.error('DailyTalk TTS voice person 8 unavailable (EOM)');
      return false;
    }
    if (onState) onState('downloading');
    return await this.downloadVoice(target);
  }
  private async downloadVoice(voice: textToSpeech.VoiceInfo): Promise<boolean> {
    return await new Promise<boolean>((resolve) => {
      let settled = false;
      let timer: number = -1;
      const finish = (ok: boolean): void => {
        if (settled) return;
        settled = true;
        if (timer >= 0) clearTimeout(timer);
        resolve(ok);
      };
      timer = setTimeout(() => {
        console.error('DailyTalk TTS voice download timed out');
        finish(false);
      }, VOICE_DOWNLOAD_TIMEOUT_MS);
      try {
        textToSpeech.downloadVoice({
          requestId: 'dtdownload' + Date.now(),
          language: voice.language,
          person: voice.person,
          style: voice.style ? voice.style : TTS_STYLE
        }, (error: BusinessError, response: textToSpeech.DownloadResponse) => {
          if (error) {
            if (error.code === VOICE_ALREADY_DOWNLOADED) {
              finish(true);
              return;
            }
            console.error(`DailyTalk voice download request failed ${error.code}: ${error.message}`);
            finish(false);
            return;
          }
          response.on('start', (message: string) => { console.info('DailyTalk voice download start: ' + message); });
          response.on('progress', (progress: string) => { console.info('DailyTalk voice download progress: ' + progress); });
          response.on('complete', (_info: textToSpeech.VoiceInfo) => { finish(true); });
          response.on('error', (err: BusinessError) => {
            console.error(`DailyTalk voice download error ${err.code}: ${err.message}`);
            finish(false);
          });
        });
      } catch (error) {
        console.error('DailyTalk downloadVoice threw: ' + String(error));
        finish(false);
      }
    });
  }
  speak(text: string): boolean {
    if (!this.engine) return false;
    try { this.engine.speak(text, { requestId: String(Date.now()) }); return true; }
    catch (error) { console.error('DailyTalk speak failed: ' + String(error)); return false; }
  }
  async requestMicrophone(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const result = await abilityAccessCtrl.createAtManager()
        .requestPermissionsFromUser(context, ['ohos.permission.MICROPHONE']);
      return result.authResults.length > 0 && result.authResults[0] === 0;
    } catch (error) { console.error('Microphone permission request failed: ' + String(error)); return false; }
  }
  private closeRecorderFd(): void {
    if (this.fd >= 0) {
      try { fileIo.closeSync(this.fd); } catch (_) {}
      this.fd = -1;
    }
  }
  private closePlaybackFd(): void {
    if (this.playbackFd >= 0) {
      try { fileIo.closeSync(this.playbackFd); } catch (_) {}
      this.playbackFd = -1;
    }
  }
  private sweepStaleRecordings(filesDir: string): void {
    try {
      const names = fileIo.listFileSync(filesDir);
      for (const name of names) {
        if (name.startsWith('practice-') && name.endsWith('.m4a')) {
          try { fileIo.unlinkSync(filesDir + '/' + name); } catch (_) {}
        }
      }
    } catch (error) { console.error('Recording sweep failed: ' + String(error)); }
  }
  async start(context: common.UIAbilityContext): Promise<string> {
    await this.deleteRecording();
    this.sweepStaleRecordings(context.filesDir);
    this.recordingFile = context.filesDir + '/practice-' + Date.now() + '.m4a';
    const file = fileIo.openSync(this.recordingFile,
      fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    this.fd = file.fd;
    try {
      this.recorder = await media.createAVRecorder();
      await this.recorder.prepare({ audioSourceType: media.AudioSourceType.AUDIO_SOURCE_TYPE_MIC,
        profile: { audioBitrate: 64000, audioChannels: 1, audioCodec: media.CodecMimeType.AUDIO_AAC,
          audioSampleRate: 44100, fileFormat: media.ContainerFormatType.CFT_MPEG_4A },
        url: 'fd://' + this.fd });
      await this.recorder.start();
      return this.recordingFile;
    } catch (error) {
      if (this.recorder) { try { await this.recorder.release(); } catch (_) {} this.recorder = null; }
      this.closeRecorderFd();
      await this.deleteRecording();
      throw new Error(String(error));
    }
  }
  async stop(): Promise<string> {
    if (!this.recorder) return this.recordingFile;
    try {
      await this.recorder.stop();
      await this.recorder.release();
    } finally {
      this.recorder = null;
      this.closeRecorderFd();
    }
    return this.recordingFile;
  }
  async play(onCompleted?: () => void): Promise<boolean> {
    if (!this.recordingFile) return false;
    try {
      if (this.player) {
        try { await this.player.release(); } catch (_) {}
        this.player = null;
      }
      this.closePlaybackFd();
      const file = fileIo.openSync(this.recordingFile, fileIo.OpenMode.READ_ONLY);
      this.playbackFd = file.fd;
      const player = await media.createAVPlayer();
      this.player = player;
      return await new Promise<boolean>((resolve) => {
        let settled = false;
        const finish = (ok: boolean): void => {
          if (!settled) { settled = true; resolve(ok); }
        };
        player.on('stateChange', (state: media.AVPlayerState) => {
          if (state === 'initialized') {
            player.prepare().catch((error: Error) => {
              console.error('Recording prepare failed: ' + String(error));
              finish(false);
            });
          } else if (state === 'prepared') {
            player.play().then(() => finish(true)).catch((error: Error) => {
              console.error('Recording play failed: ' + String(error));
              finish(false);
            });
          } else if (state === 'completed') {
            if (this.player === player) this.player = null;
            player.release().catch(() => {});
            if (onCompleted) onCompleted();
          } else if (state === 'error') {
            finish(false);
          }
        });
        player.on('error', (error: BusinessError) => {
          console.error('Recording player error: ' + String(error));
          finish(false);
        });
        try {
          player.url = 'fd://' + file.fd;
        } catch (error) {
          console.error('Recording url failed: ' + String(error));
          finish(false);
        }
      });
    } catch (error) { console.error('Recording playback failed: ' + String(error)); return false; }
  }
  async deleteRecording(): Promise<void> {
    if (this.recorder) {
      try { await this.stop(); } catch (_) {}
      this.recorder = null;
    }
    if (this.player) {
      try { await this.player.release(); } catch (_) {}
      this.player = null;
    }
    this.closePlaybackFd();
    if (this.recordingFile) {
      try { fileIo.unlinkSync(this.recordingFile); } catch (_) {}
      this.recordingFile = '';
    }
  }
  hasRecording(): boolean { return this.recordingFile.length > 0; }
}
