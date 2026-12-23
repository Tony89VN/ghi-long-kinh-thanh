import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/engines/phrase_scramble_engine.dart';
import '../../../domain/models/memory_verse.dart';

class PhraseScramblePracticeView extends StatefulWidget {
  const PhraseScramblePracticeView({
    super.key,
    required this.verse,
    required this.fontScale,
    required this.onComplete,
  });

  final MemoryVerse verse;
  final double fontScale;
  final ValueChanged<double> onComplete;

  @override
  State<PhraseScramblePracticeView> createState() =>
      _PhraseScramblePracticeViewState();
}

class _PhraseScramblePracticeViewState
    extends State<PhraseScramblePracticeView> {
  late PhraseScramblePuzzle _puzzle;
  final List<PhraseChunk> _selected = [];
  bool? _checkedResult;
  int _wrongChecks = 0;
  int _seed = 1;

  @override
  void initState() {
    super.initState();
    _initPuzzle();
  }

  @override
  void didUpdateWidget(covariant PhraseScramblePracticeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verse.id != widget.verse.id) {
      _initPuzzle();
    }
  }

  void _initPuzzle() {
    _puzzle = PhraseScrambleEngine.generate(
      widget.verse.text,
      seed: widget.verse.id.hashCode + _seed,
    );
    _selected.clear();
    _checkedResult = null;
    _wrongChecks = 0;
  }

  List<PhraseChunk> get _remaining => _puzzle.shuffledChoices
      .where((c) => !_selected.any((s) => s.id == c.id))
      .toList();

  void _check() {
    final ok = _puzzle.isCorrect(_selected);
    setState(() {
      _checkedResult = ok;
      if (!ok) _wrongChecks++;
    });
    if (ok) {
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  double get _accuracy {
    if (_checkedResult != true) return 0.7;
    return (1.0 - _wrongChecks * 0.15).clamp(0.45, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final allPlaced = _selected.length == _puzzle.correctOrder.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Chạm từng cụm bên dưới theo đúng thứ tự câu gốc (chạm cụm đã chọn để gỡ lại).',
          style: TextStyle(color: palette.textSecondary, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Card(
          child: Container(
            constraints: const BoxConstraints(minHeight: 110),
            padding: const EdgeInsets.all(14),
            child: _selected.isEmpty
                ? Center(
                    child: Text(
                      'Thứ tự câu của bạn sẽ hiện ở đây…',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final chunk in _selected)
                        InputChip(
                          label: Text(
                            chunk.text,
                            style: TextStyle(
                              fontSize: 15 * widget.fontScale,
                              color: _checkedResult == true
                                  ? palette.success
                                  : palette.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          backgroundColor: _checkedResult == true
                              ? palette.successSoft
                              : _checkedResult == false
                                  ? palette.errorSoft
                                  : palette.accentSoft,
                          side: BorderSide(
                            color: _checkedResult == true
                                ? palette.success
                                : _checkedResult == false
                                    ? palette.error
                                    : palette.accent,
                          ),
                          onPressed: _checkedResult == true
                              ? null
                              : () => setState(() {
                                    _selected.remove(chunk);
                                    _checkedResult = null;
                                  }),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        if (_checkedResult == false)
          Semantics(
            container: true,
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Thứ tự chưa khớp hoàn toàn. Hãy chạm vào cụm cần đổi và sắp xếp lại nhé!',
                style: TextStyle(
                  color: palette.error,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        if (_checkedResult == true)
          Semantics(
            container: true,
            liveRegion: true,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.successSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded, color: palette.success),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Chính xác! (${(_accuracy * 100).round()}%)',
                      style: TextStyle(
                        color: palette.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_remaining.isNotEmpty) ...[
          Text(
            'Các cụm từ:',
            style: TextStyle(
              color: palette.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chunk in _remaining)
                ActionChip(
                  label: Text(
                    chunk.text,
                    style: TextStyle(
                      fontSize: 15 * widget.fontScale,
                      color: palette.textPrimary,
                    ),
                  ),
                  backgroundColor: palette.surface,
                  side: BorderSide(color: palette.borderControl),
                  onPressed: () => setState(() {
                    _selected.add(chunk);
                    _checkedResult = null;
                  }),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() {
                  _seed++;
                  _initPuzzle();
                }),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Xáo trộn lại'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _checkedResult == true
                  ? FilledButton.icon(
                      onPressed: () => widget.onComplete(_accuracy),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Đánh giá SRS'),
                    )
                  : FilledButton.icon(
                      onPressed: allPlaced ? _check : null,
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Kiểm tra'),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
