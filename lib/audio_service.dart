import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:record/record.dart';

const kSampleRate = 16000;

class AudioService {
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  bool _ready = false;

  Future<void> init() async {
    await FlutterPcmSound.setup(sampleRate: kSampleRate, channelCount: 1);
    FlutterPcmSound.setFeedThreshold(kSampleRate ~/ 10);
    _ready = true;
  }

  /// Start capturing mic audio; [onChunk] gets raw PCM16 mono 16kHz.
  Future<void> startTalking(void Function(Uint8List) onChunk) async {
    if (_sub != null) return;
    final stream = await _recorder.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: kSampleRate,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
    ));
    _sub = stream.listen((chunk) {
      // Keep packets small (well under Nearby's 32KB limit).
      const max = 3200; // 100ms
      for (var i = 0; i < chunk.length; i += max) {
        final end = (i + max < chunk.length) ? i + max : chunk.length;
        onChunk(Uint8List.sublistView(chunk, i, end));
      }
    });
  }

  Future<void> stopTalking() async {
    await _sub?.cancel();
    _sub = null;
    if (await _recorder.isRecording()) await _recorder.stop();
  }

  void play(Uint8List pcm) {
    if (!_ready || pcm.length < 2) return;
    final copy = Uint8List.fromList(pcm); // guarantees 2-byte alignment
    final samples = copy.buffer.asInt16List(0, copy.length ~/ 2);
    FlutterPcmSound.feed(PcmArrayInt16.fromList(samples));
  }

  Future<void> dispose() async {
    await stopTalking();
    await _recorder.dispose();
    await FlutterPcmSound.release();
  }
}
