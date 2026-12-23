import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/engines/fill_blank_engine.dart';
import '../../../domain/models/memory_verse.dart';

class FillBlankPracticeView extends StatefulWidget {
  const FillBlankPracticeView({
    super.key,
    required this.verse,
    required this.fontScale,
    required this.onComplete,
  });

  final MemoryVerse verse;
  final double fontScale;
  final ValueChanged<double> onComplete;

  @override
  State<FillBlankPracticeView> createState() => _FillBlankPracticeViewState();
}

class _FillBlankPracticeViewState extends State<FillBlankPracticeView> {
  late FillBlankPuzzle _puzzle;
  final Map<int, String> _filled = {};
  int? _activeBlankIndex;
  int _wrongAttempts = 0;
  int _seed = 1;

  @override
  void initState() {
    super.initState();
    _generatePuzzle();
  }

  @override
  void didUpdateWidget(covariant FillBlankPracticeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verse.id != widget.verse.id) {
      _generatePuzzle();
    }
  }

  void _generatePuzzle() {
    _puzzle = FillBlankEngine.generate(
      widget.verse.text,
      seed: widget.verse.id.hashCode + _seed,
    );
    _filled.clear();
    _wrongAttempts = 0;
    _activeBlankIndex = _puzzle.blankTokenIndices.isNotEmpty
        ? _puzzle.blankTokenIndices.first
        : null;
  }

  bool get _isComplete =>
      _filled.length == _puzzle.blankTokenIndices.length &&
      _puzzle.blankTokenIndices.isNotEmpty;

  double get _accuracy {
    final total = _puzzle.blankTokenIndices.length + _wrongAttempts;
    if (total == 0) return 1.0;
    return (_puzzle.blankTokenIndices.length / total).clamp(0.0, 1.0);
  }

  void _pickWord(String word) {
    final targetIdx = _activeBlankIndex;
    if (targetIdx == null) return;

    if (_puzzle.isAnswerCorrect(targetIdx, word)) {
      HapticFeedback.selectionClick();
      setState(() {
        _filled[targetIdx] = _puzzle.tokens[targetIdx].word;
        _activeBlankIndex = _puzzle.blankTokenIndices
            .where((idx) => !_filled.containsKey(idx))
            .firstOrNull;
      });
    } else {
      HapticFeedback.lightImpact();
      setState(() => _wrongAttempts++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 900),
          content: Text('"$word" chưa khớp vị trí này — thử từ khác nhé!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Chọn từ thích hợp để điền vào ô trống (${_filled.length}/${_puzzle.blankTokenIndices.length})',
          style: TextStyle(color: palette.textSecondary, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Wrap(
              spacing: 6,
              runSpacing: 10,
              children: [
                for (final token in _puzzle.tokens)
                  _buildToken(token.index, token.leadingPunct, token.word,
                      token.trailingPunct, palette),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_isComplete) ...[
          Text(
            'Ngân hàng từ:',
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
              for (final word in _puzzle.wordBank)
                ActionChip(
                  label: Text(
                    word,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  backgroundColor: palette.surface,
                  side: BorderSide(color: palette.border),
                  onPressed: () => _pickWord(word),
                ),
            ],
          ),
        ] else ...[
          Semantics(
            container: true,
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(16),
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
                      'Điền đúng toàn bộ! (${(_accuracy * 100).round()}%)',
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
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() {
                  _seed++;
                  _generatePuzzle();
                }),
                icon: const Icon(Icons.shuffle_rounded),
                label: const Text('Đổi bộ ô trống'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed:
                    _isComplete ? () => widget.onComplete(_accuracy) : null,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Đánh giá SRS'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildToken(
    int index,
    String leadingPunct,
    String word,
    String trailingPunct,
    AppPalette palette,
  ) {
    final fontSize = 18 * widget.fontScale;
    final isBlank = _puzzle.blankTokenIndices.contains(index);
    if (!isBlank) {
      return Text(
        '$leadingPunct$word$trailingPunct',
        style: TextStyle(
          fontSize: fontSize,
          height: 1.4,
          color: palette.textPrimary,
        ),
      );
    }

    final filledWord = _filled[index];
    final isActive = _activeBlankIndex == index;
    if (filledWord != null) {
      return Text(
        '$leadingPunct$filledWord$trailingPunct',
        style: TextStyle(
          fontSize: fontSize,
          height: 1.4,
          color: palette.success,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    final blankOrder = _puzzle.blankTokenIndices.indexOf(index) + 1;
    return Semantics(
      button: true,
      selected: isActive,
      excludeSemantics: true,
      label: isActive
          ? 'Ô trống thứ $blankOrder, đang chọn'
          : 'Ô trống thứ $blankOrder, chạm để chọn',
      child: Material(
        color: isActive ? palette.accentSoft : palette.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _activeBlankIndex = index),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isActive ? palette.accent : palette.borderControl,
                  width: isActive ? 2 : 1.2,
                ),
              ),
              child: Text(
                '${leadingPunct}_____$trailingPunct',
                style: TextStyle(
                  fontSize: fontSize - 1,
                  color: isActive ? palette.accent : palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
