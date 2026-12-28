import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/poem_document.dart';
import '../../poetry/chord_transposer.dart';
import '../../services/songwriter_audio_service.dart';

class SongwriterBar extends StatefulWidget {
  const SongwriterBar({
    super.key,
    required this.audioService,
    required this.config,
    required this.backingTrackPath,
    required this.onConfigChanged,
    required this.onBackingTrackChanged,
    required this.onInsertChord,
    required this.onTransposeChords,
  });

  final SongwriterAudioService audioService;
  final PoetryTargetConfig config;
  final String? backingTrackPath;
  final ValueChanged<PoetryTargetConfig> onConfigChanged;
  final ValueChanged<String?> onBackingTrackChanged;
  final ValueChanged<String> onInsertChord;
  final ValueChanged<int> onTransposeChords;

  @override
  State<SongwriterBar> createState() => _SongwriterBarState();
}

class _SongwriterBarState extends State<SongwriterBar> {
  bool _expanded = false;
  bool _showChordPad = false;

  Future<void> _pickAudioFile() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Выберите минус-трек (MP3, WAV, M4A, OGG)',
      type: FileType.audio,
    );
    if (picked != null && picked.path != null) {
      final path = picked.path!;
      widget.onBackingTrackChanged(path);
      await widget.audioService.setBackingTrack(path);
    }
  }

  String _fileNameFromPath(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  String _fmtDur(Duration d) {
    final mins = d.inMinutes;
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.audioService,
      builder: (context, _) {
        final svc = widget.audioService;
        svc.syncConfig(widget.config.bpm, widget.config.timeSignature);
        final trackPath = widget.backingTrackPath;

        return Container(
          margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Compact single-row summary bar (ideal on small Android screens!)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: <Widget>[
                    // Metronome Play/Stop button (40x40 touch target)
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: svc.isMetronomeRunning
                          ? 'Остановить метроном'
                          : 'Запустить метроном',
                      onPressed: () {
                        svc.toggleMetronome(
                          bpmOverride: widget.config.bpm,
                          sigOverride: widget.config.timeSignature,
                        );
                      },
                      icon: Icon(
                        svc.isMetronomeRunning
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Beat LEDs + BPM label
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _expanded = !_expanded),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              '${widget.config.bpm} BPM',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            ...List<Widget>.generate(
                              widget.config.timeSignature.beatsPerBar,
                              (i) {
                                final beatNum = i + 1;
                                final active = svc.isMetronomeRunning &&
                                    svc.currentBeat == beatNum;
                                final isFirst = beatNum == 1;
                                return Container(
                                  width: active ? 10 : 7,
                                  height: active ? 10 : 7,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: active
                                        ? (isFirst
                                            ? cs.primary
                                            : Colors.amber.shade700)
                                        : cs.outlineVariant,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Quick Minus-track play or attach button
                    if (trackPath != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: svc.isTrackPlaying
                            ? 'Пауза минус-трека'
                            : 'Воспроизвести минус-трек',
                        onPressed: () => svc.toggleTrackPlayback(trackPath),
                        icon: Icon(
                          svc.isTrackPlaying
                              ? Icons.pause_circle_filled
                              : Icons.music_note_rounded,
                          color: cs.primary,
                        ),
                      )
                    else
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Прикрепить минус-трек (.mp3 / .wav)',
                        onPressed: _pickAudioFile,
                        icon: const Icon(Icons.audio_file_outlined, size: 20),
                      ),
                    // Quick Chord Pad toggle
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Палитра аккордов и транспонирование',
                      onPressed: () =>
                          setState(() => _showChordPad = !_showChordPad),
                      icon: Icon(
                        Icons.piano,
                        size: 20,
                        color: _showChordPad ? cs.primary : null,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: _expanded
                          ? 'Свернуть студию песни'
                          : 'Развернуть метроном и плеер',
                      onPressed: () => setState(() => _expanded = !_expanded),
                      icon: Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),

              // Expandable Chord Pad + Semitone Transposer (-1 / +1)
              if (_showChordPad) ...<Widget>[
                const Divider(height: 1),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            'Аккорды:',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              minimumSize: const Size(44, 34),
                            ),
                            onPressed: () => widget.onTransposeChords(-1),
                            icon: const Icon(Icons.remove, size: 15),
                            label: const Text('−1 пт'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              minimumSize: const Size(44, 34),
                            ),
                            onPressed: () => widget.onTransposeChords(1),
                            icon: const Icon(Icons.add, size: 15),
                            label: const Text('+1 пт'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: ChordTransposer.commonSongChords
                              .map(
                                (chord) => Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    label: Text(
                                      chord,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () => widget.onInsertChord(chord),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Expanded Metronome + Backing Track Controls
              if (_expanded) ...<Widget>[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          FilledButton.tonalIcon(
                            onPressed: () {
                              final tapped = svc.registerTapTempo();
                              if (tapped != null) {
                                widget.onConfigChanged(
                                  widget.config.copyWith(bpm: tapped),
                                );
                              }
                            },
                            icon: const Icon(Icons.touch_app, size: 17),
                            label: const Text('Настучать темп'),
                          ),
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: '−2 BPM',
                            onPressed: () {
                              final next =
                                  (widget.config.bpm - 2).clamp(45, 220);
                              widget.onConfigChanged(
                                widget.config.copyWith(bpm: next),
                              );
                            },
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: '+2 BPM',
                            onPressed: () {
                              final next =
                                  (widget.config.bpm + 2).clamp(45, 220);
                              widget.onConfigChanged(
                                widget.config.copyWith(bpm: next),
                              );
                            },
                            icon: const Icon(Icons.add, size: 18),
                          ),
                          FilterChip(
                            selected: svc.soundEnabled,
                            label: const Text('Звук клика'),
                            avatar: Icon(
                              svc.soundEnabled
                                  ? Icons.volume_up_outlined
                                  : Icons.volume_off_outlined,
                              size: 16,
                            ),
                            onSelected: svc.setSoundEnabled,
                          ),
                          ...TimeSignaturePreset.values.map(
                            (sig) => ChoiceChip(
                              label: Text(sig.label),
                              selected: widget.config.timeSignature == sig,
                              onSelected: (_) {
                                widget.onConfigChanged(
                                  widget.config.copyWith(timeSignature: sig),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Instrumental track section
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: trackPath == null
                            ? Row(
                                children: <Widget>[
                                  const Icon(Icons.audiotrack_outlined, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Минус-трек не выбран',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: _pickAudioFile,
                                    icon: const Icon(Icons.folder_open, size: 16),
                                    label: const Text('Выбрать MP3/WAV'),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () =>
                                            svc.toggleTrackPlayback(trackPath),
                                        icon: Icon(
                                          svc.isTrackPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: svc.stopTrack,
                                        icon: const Icon(Icons.stop_rounded),
                                      ),
                                      Expanded(
                                        child: Text(
                                          _fileNameFromPath(trackPath),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Повтор трека',
                                        onPressed: svc.toggleLoopTrack,
                                        icon: Icon(
                                          Icons.repeat_rounded,
                                          size: 18,
                                          color:
                                              svc.loopTrack ? cs.primary : null,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Сменить файл',
                                        onPressed: _pickAudioFile,
                                        icon: const Icon(
                                          Icons.folder_open,
                                          size: 18,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Открепить минус',
                                        onPressed: () {
                                          svc.setBackingTrack(null);
                                          widget.onBackingTrackChanged(null);
                                        },
                                        icon: const Icon(Icons.close, size: 18),
                                      ),
                                    ],
                                  ),
                                  if (svc.trackDuration.inMilliseconds > 0)
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          _fmtDur(svc.trackPosition),
                                          style: theme.textTheme.labelSmall,
                                        ),
                                        Expanded(
                                          child: Slider(
                                            value: svc
                                                .trackPosition.inMilliseconds
                                                .clamp(
                                                  0,
                                                  svc.trackDuration
                                                      .inMilliseconds,
                                                )
                                                .toDouble(),
                                            max: svc
                                                .trackDuration.inMilliseconds
                                                .toDouble(),
                                            onChanged: (ms) {
                                              svc.seekTrack(
                                                Duration(
                                                  milliseconds: ms.round(),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                        Text(
                                          _fmtDur(svc.trackDuration),
                                          style: theme.textTheme.labelSmall,
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
