import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/engines/first_letter_engine.dart';
import '../../../domain/models/memory_verse.dart';

class FirstLetterPracticeView extends StatefulWidget {
  const FirstLetterPracticeView({
    super.key,
    required this.verse,
    required this.fontScale,
    required this.strictMode,
    required this.onComplete,
  });

  final MemoryVerse verse;
  final double fontScale;
  final bool strictMode;
  final ValueChanged<double> onComplete;

  @override
  State<FirstLetterPracticeView> createState() =>
      _FirstLetterPracticeViewState();
}

class _FirstLetterPracticeViewState extends State<FirstLetterPracticeView> {
  late FirstLetterState _state;
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _state = FirstLetterEngine.create(widget.verse.text);
  }

  @override
  void didUpdateWidget(covariant FirstLetterPracticeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verse.id != widget.verse.id) {
      _state = FirstLetterEngine.create(widget.verse.text);
      _inputController.clear();
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onInputChanged(String value) {
    if (value.isEmpty) return;
    final lastChar = String.fromCharCode(value.runes.last);
    _inputController.clear();

    final (nextState, result) = FirstLetterEngine.submitChar(
      _state,
      lastChar,
      strictMode: widget.strictMode,
    );

    if (result == FirstLetterResult.incorrect) {
      HapticFeedback.lightImpact();
    } else if (result == FirstLetterResult.correct) {
      HapticFeedback.selectionClick();
    }

    setState(() => _state = nextState);
  }

  void _reset() {
    setState(() {
      _state = FirstLetterEngine.create(widget.verse.text);
      _inputController.clear();
    });
    _focusNode.requestFocus();
  }

  void _hint() {
    setState(() {
      _state = FirstLetterEngine.revealHint(_state);
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accuracyPct = (_state.accuracy * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: _state.progress,
          minHeight: 8,
          borderRadius: BorderRadius.circular(8),
          backgroundColor: palette.surfaceMuted,
          color: _state.isComplete ? palette.success : palette.accent,
          semanticsLabel:
              'Tiến độ gõ chữ cái đầu: ${_state.currentWordPointer} trên ${_state.totalWords} từ',
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Từ ${_state.currentWordPointer}/${_state.totalWords}',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.strictMode
                    ? 'Chính xác • $accuracyPct%'
                    : 'Linh hoạt • $accuracyPct%',
                style: TextStyle(
                  color:
                      _state.lastWrong ? palette.error : palette.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _focusNode.requestFocus(),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Wrap(
                spacing: 6,
                runSpacing: 8,
                children: [
                  for (final token in _state.tokens)
                    _buildToken(token.index, token.leadingPunct, token.word,
                        token.trailingPunct, palette),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (!_state.isComplete) ...[
          TextField(
            controller: _inputController,
            focusNode: _focusNode,
            autofocus: false,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.none,
            onChanged: _onInputChanged,
            decoration: InputDecoration(
              labelText: 'Gõ chữ cái đầu của từ tiếp theo',
              hintText: widget.strictMode
                  ? 'Phân biệt đ/d, â/ă/a...'
                  : 'VD: gõ "d" cho Đức / đến, "v" cho Vì...',
              prefixIcon: Icon(
                Icons.keyboard_rounded,
                color: _state.lastWrong ? palette.error : palette.accent,
              ),
              errorText: _state.lastWrong
                  ? 'Chưa đúng chữ cái đầu — thử lại hoặc bấm Gợi ý'
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _hint,
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  label: const Text('Gợi ý 1 từ'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Làm lại'),
                ),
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
                border: Border.all(
                  color: palette.success.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                children: [
                  Icon(Icons.verified_rounded,
                      color: palette.success, size: 32),
                  const SizedBox(height: 6),
                  Text(
                    'Hoàn thành! Độ chính xác $accuracyPct%',
                    style: TextStyle(
                      color: palette.success,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gợi ý đã dùng: ${_state.hintsUsed} • Lần gõ sai: ${_state.wrongAttempts}',
                    style: TextStyle(color: palette.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Luyện lại'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => widget.onComplete(_state.accuracy),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Đánh giá SRS'),
                ),
              ),
            ],
          ),
        ],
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
    if (word.isEmpty) {
      return Text(
        leadingPunct,
        style: TextStyle(fontSize: fontSize, color: palette.textPrimary),
      );
    }

    final currentTokenIdx = _state.currentTokenIndex;
    final wordOrderIdx = _state.wordPositions.indexOf(index);
    final revealed = wordOrderIdx < _state.currentWordPointer;
    final isCurrent = currentTokenIdx == index;

    if (revealed) {
      return Text(
        '$leadingPunct$word$trailingPunct',
        style: TextStyle(
          fontSize: fontSize,
          height: 1.4,
          color: palette.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      );
    }

    if (isCurrent) {
      return Semantics(
        label: 'Từ tiếp theo cần gõ chữ cái đầu',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: _state.lastWrong ? palette.errorSoft : palette.accentSoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _state.lastWrong ? palette.error : palette.accent,
              width: 1.8,
            ),
          ),
          child: Text(
            '$leadingPunct?$trailingPunct',
            style: TextStyle(
              fontSize: fontSize,
              color: _state.lastWrong ? palette.error : palette.accent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Từ chưa mở',
      excludeSemantics: true,
      child: Text(
        '$leadingPunct•••$trailingPunct',
        style: TextStyle(
          fontSize: fontSize - 1,
          color: palette.textSecondary,
          height: 1.4,
        ),
      ),
    );
  }
}
