import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/poem_document.dart';

/// Synthesizes crisp studio metronome clicks in memory (16-bit 44.1kHz PCM WAV)
/// and manages both the Metronome and the Instrumental Backing Track player.
class SongwriterAudioService extends ChangeNotifier {
  SongwriterAudioService() {
    _accentClickWav = _synthesizeClickWav(frequencyHz: 1180, durationMs: 36, gain: 0.75);
    _weakClickWav = _synthesizeClickWav(frequencyHz: 760, durationMs: 28, gain: 0.48);
  }

  late final Uint8List _accentClickWav;
  late final Uint8List _weakClickWav;

  AudioPlayer? _clickPlayer;
  AudioPlayer? _trackPlayer;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<PlayerState>? _stateSub;

  // Metronome state
  bool _isMetronomeRunning = false;
  bool _soundEnabled = true;
  int _bpm = 110;
  TimeSignaturePreset _timeSignature = TimeSignaturePreset.fourFour;
  int _currentBeat = 0; // 1..beatsPerBar when running, 0 when stopped
  Timer? _metronomeTimer;
  final List<DateTime> _tapTimestamps = <DateTime>[];

  // Backing track state
  String? _loadedTrackPath;
  bool _isTrackPlaying = false;
  bool _loopTrack = false;
  Duration _trackPosition = Duration.zero;
  Duration _trackDuration = Duration.zero;

  bool get isMetronomeRunning => _isMetronomeRunning;
  bool get soundEnabled => _soundEnabled;
  int get bpm => _bpm;
  TimeSignaturePreset get timeSignature => _timeSignature;
  int get currentBeat => _currentBeat;

  String? get loadedTrackPath => _loadedTrackPath;
  bool get isTrackPlaying => _isTrackPlaying;
  bool get loopTrack => _loopTrack;
  Duration get trackPosition => _trackPosition;
  Duration get trackDuration => _trackDuration;

  void syncConfig(int newBpm, TimeSignaturePreset newSig) {
    final clampedBpm = newBpm.clamp(45, 220);
    final changed = clampedBpm != _bpm || newSig != _timeSignature;
    _bpm = clampedBpm;
    _timeSignature = newSig;
    if (changed && _isMetronomeRunning) {
      _restartMetronomeTimer();
    }
  }

  void setSoundEnabled(bool value) {
    _soundEnabled = value;
    notifyListeners();
  }

  void toggleMetronome({int? bpmOverride, TimeSignaturePreset? sigOverride}) {
    if (bpmOverride != null) _bpm = bpmOverride.clamp(45, 220);
    if (sigOverride != null) _timeSignature = sigOverride;
    if (_isMetronomeRunning) {
      stopMetronome();
    } else {
      startMetronome();
    }
  }

  void startMetronome() {
    _isMetronomeRunning = true;
    _currentBeat = 0;
    _tickBeat();
    _restartMetronomeTimer();
    notifyListeners();
  }

  void stopMetronome() {
    _metronomeTimer?.cancel();
    _metronomeTimer = null;
    _isMetronomeRunning = false;
    _currentBeat = 0;
    notifyListeners();
  }

  /// Calculates BPM from consecutive user taps ("Настучать темп").
  int? registerTapTempo() {
    final now = DateTime.now();
    if (_tapTimestamps.isNotEmpty &&
        now.difference(_tapTimestamps.last).inMilliseconds > 2200) {
      _tapTimestamps.clear();
    }
    _tapTimestamps.add(now);
    if (_tapTimestamps.length > 6) {
      _tapTimestamps.removeAt(0);
    }
    if (_tapTimestamps.length < 2) return null;

    int totalMs = 0;
    for (int i = 1; i < _tapTimestamps.length; i++) {
      totalMs +=
          _tapTimestamps[i].difference(_tapTimestamps[i - 1]).inMilliseconds;
    }
    final avgMs = totalMs / (_tapTimestamps.length - 1);
    if (avgMs <= 0) return null;
    final calculatedBpm = (60000 / avgMs).round().clamp(45, 220);
    _bpm = calculatedBpm;
    if (_isMetronomeRunning) {
      _restartMetronomeTimer();
    }
    notifyListeners();
    return calculatedBpm;
  }

  void _restartMetronomeTimer() {
    _metronomeTimer?.cancel();
    // In 6/8, eighth-note subdivision feels natural; otherwise quarter-note BPM
    final intervalMs = (60000 / _bpm).round().clamp(180, 1500);
    _metronomeTimer = Timer.periodic(
      Duration(milliseconds: intervalMs),
      (_) => _tickBeat(),
    );
  }

  void _tickBeat() {
    _currentBeat = (_currentBeat % _timeSignature.beatsPerBar) + 1;
    notifyListeners();
    if (_soundEnabled) {
      _playClickSound(isAccent: _currentBeat == 1);
    }
  }

  Future<void> _playClickSound({required bool isAccent}) async {
    try {
      _clickPlayer ??= AudioPlayer();
      await _clickPlayer!.stop();
      await _clickPlayer!.play(
        BytesSource(isAccent ? _accentClickWav : _weakClickWav),
        volume: isAccent ? 0.9 : 0.65,
      );
    } catch (_) {
      // Headless tests or device without audio output: continue visual metronome cleanly.
    }
  }

  // --- Instrumental Backing Track Player ---

  Future<void> setBackingTrack(String? filePath) async {
    if (filePath == _loadedTrackPath) return;
    await stopTrack();
    _loadedTrackPath = filePath;
    _trackPosition = Duration.zero;
    _trackDuration = Duration.zero;
    notifyListeners();
  }

  Future<void> toggleTrackPlayback(String filePath) async {
    try {
      _ensureTrackPlayerInitialized();
      if (_loadedTrackPath != filePath) {
        _loadedTrackPath = filePath;
        _trackPosition = Duration.zero;
        await _trackPlayer!.play(DeviceFileSource(filePath));
        _isTrackPlaying = true;
      } else if (_isTrackPlaying) {
        await _trackPlayer!.pause();
        _isTrackPlaying = false;
      } else {
        if (_trackPosition > Duration.zero &&
            _trackPosition < _trackDuration) {
          await _trackPlayer!.resume();
        } else {
          await _trackPlayer!.play(DeviceFileSource(filePath));
        }
        _isTrackPlaying = true;
      }
      notifyListeners();
    } catch (_) {
      _isTrackPlaying = false;
      notifyListeners();
    }
  }

  Future<void> stopTrack() async {
    try {
      await _trackPlayer?.stop();
    } catch (_) {}
    _isTrackPlaying = false;
    _trackPosition = Duration.zero;
    notifyListeners();
  }

  Future<void> seekTrack(Duration position) async {
    try {
      await _trackPlayer?.seek(position);
      _trackPosition = position;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> toggleLoopTrack() async {
    _loopTrack = !_loopTrack;
    try {
      _ensureTrackPlayerInitialized();
      await _trackPlayer!.setReleaseMode(
        _loopTrack ? ReleaseMode.loop : ReleaseMode.stop,
      );
    } catch (_) {}
    notifyListeners();
  }

  void _ensureTrackPlayerInitialized() {
    if (_trackPlayer != null) return;
    _trackPlayer = AudioPlayer();
    _posSub = _trackPlayer!.onPositionChanged.listen((pos) {
      _trackPosition = pos;
      notifyListeners();
    });
    _durSub = _trackPlayer!.onDurationChanged.listen((dur) {
      _trackDuration = dur;
      notifyListeners();
    });
    _stateSub = _trackPlayer!.onPlayerStateChanged.listen((state) {
      _isTrackPlaying = state == PlayerState.playing;
      if (state == PlayerState.completed) {
        _trackPosition = Duration.zero;
      }
      notifyListeners();
    });
  }

  /// Generates a 44.1kHz 16-bit mono PCM WAV buffer with a clean percussive sine+harmonic click.
  static Uint8List _synthesizeClickWav({
    required double frequencyHz,
    required int durationMs,
    required double gain,
  }) {
    const int sampleRate = 44100;
    final int numSamples = (sampleRate * durationMs) ~/ 1000;
    final int dataByteCount = numSamples * 2;
    final ByteData bd = ByteData(44 + dataByteCount);

    void writeAscii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        bd.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    // RIFF WAV header
    writeAscii(0, 'RIFF');
    bd.setUint32(4, 36 + dataByteCount, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little); // PCM chunk size
    bd.setUint16(20, 1, Endian.little); // PCM format = 1
    bd.setUint16(22, 1, Endian.little); // Mono = 1 channel
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    bd.setUint16(32, 2, Endian.little); // Block align
    bd.setUint16(34, 16, Endian.little); // Bits per sample
    writeAscii(36, 'data');
    bd.setUint32(40, dataByteCount, Endian.little);

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;
      final double progress = i / numSamples;
      // Fast attack (1.5 ms) + smooth exponential woodblock decay
      final double attack = i < 65 ? (i / 65.0) : 1.0;
      final double decay = math.exp(-7.5 * progress);
      final double wave = math.sin(2 * math.pi * frequencyHz * t) +
          0.25 * math.sin(2 * math.pi * (frequencyHz * 1.5) * t);
      final double sample = (wave * attack * decay * gain).clamp(-1.0, 1.0);
      bd.setInt16(44 + i * 2, (sample * 32767).round(), Endian.little);
    }

    return bd.buffer.asUint8List();
  }

  @override
  void dispose() {
    _metronomeTimer?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    try {
      _clickPlayer?.dispose();
      _trackPlayer?.dispose();
    } catch (_) {}
    super.dispose();
  }
}
