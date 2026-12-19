import { common, abilityAccessCtrl } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';
import { fileIo } from '@kit.CoreFileKit';
import { textToSpeech } from '@kit.CoreSpeechKit';

export class AudioService {
  private engine: textToSpeech.TextToSpeechEngine | null = null;
  private recorder: media.AVRecorder | null = null;
  private player: media.AVPlayer | null = null;
  private recordingFile: string = '';
  private fd: number = -1;
  private playbackFd: number = -1;
  private ttsFailure: (() => void) | null = null;

  async initTts(onFailure: () => void): Promise<boolean> {
    this.ttsFailure = onFailure;
    if (this.engine) return true;
    try {
      this.engine = await textToSpeech.createEngine({ language: 'en-US', person: 8, online: 1 });
      this.engine.setListener({
        onStart: () => {}, onComplete: () => {}, onStop: () => {},
        onError: (_id: string, code: number, message: string) => {
          console.error(`DailyTalk TTS error ${code}: ${message}`);
          if (this.ttsFailure) this.ttsFailure();
        }
      });
      return true;
    } catch (error) {
      console.error('DailyTalk offline TTS unavailable: ' + String(error));
      if (this.ttsFailure) this.ttsFailure();
      return false;
    }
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
  async start(context: common.UIAbilityContext): Promise<string> {
    await this.deleteRecording();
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
      fileIo.closeSync(this.fd); this.fd = -1;
      await this.deleteRecording();
      throw new Error(String(error));
    }
  }
  async stop(): Promise<string> {
    if (!this.recorder) return this.recordingFile;
    await this.recorder.stop();
    await this.recorder.release(); this.recorder = null;
    if (this.fd >= 0) { fileIo.closeSync(this.fd); this.fd = -1; }
    return this.recordingFile;
  }
  async play(): Promise<boolean> {
    if (!this.recordingFile) return false;
    try {
      if (this.player) { await this.player.release(); this.player = null; }
      if (this.playbackFd >= 0) { fileIo.closeSync(this.playbackFd); this.playbackFd = -1; }
      const file = fileIo.openSync(this.recordingFile, fileIo.OpenMode.READ_ONLY);
      this.playbackFd = file.fd;
      this.player = await media.createAVPlayer();
      this.player.url = 'fd://' + file.fd;
      await this.player.prepare();
      await this.player.play();
      return true;
    } catch (error) { console.error('Recording playback failed: ' + String(error)); return false; }
  }
  async deleteRecording(): Promise<void> {
    if (this.recorder) { try { await this.stop(); } catch (_) {} }
    if (this.player) { try { await this.player.release(); } catch (_) {} this.player = null; }
    if (this.playbackFd >= 0) { fileIo.closeSync(this.playbackFd); this.playbackFd = -1; }
    if (this.recordingFile) {
      try { fileIo.unlinkSync(this.recordingFile); } catch (_) {}
      this.recordingFile = '';
    }
  }
  hasRecording(): boolean { return this.recordingFile.length > 0; }
}
