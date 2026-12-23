import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/engines/progressive_masking_engine.dart';
import '../../../domain/models/memory_verse.dart';

class MaskingPracticeView extends StatefulWidget {
  const MaskingPracticeView({
    super.key,
    required this.verse,
    required this.fontScale,
    required this.onComplete,
  });

  final MemoryVerse verse;
  final double fontScale;
  final ValueChanged<double> onComplete;

  @override
  State<MaskingPracticeView> createState() => _MaskingPracticeViewState();
}

class _MaskingPracticeViewState extends State<MaskingPracticeView> {
  late ProgressiveMaskingEngine _engine;
  MaskLevel _level = MaskLevel.p0;
  final Set<int> _peekedIndices = {};
  int _peekCount = 0;

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  @override
  void didUpdateWidget(covariant MaskingPracticeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verse.id != widget.verse.id) {
      _initEngine();
    }
  }

  void _initEngine() {
    _engine = ProgressiveMaskingEngine(
      verseText: widget.verse.text,
      seed: widget.verse.id.hashCode,
    );
    _level = MaskLevel.p0;
    _peekedIndices.clear();
    _peekCount = 0;
  }

  void _selectLevel(MaskLevel level) {
    setState(() {
      _level = level;
      _peekedIndices.clear();
    });
  }

  double _estimateAccuracy() {
    final total = _engine.totalWords;
    if (total == 0) return 1.0;
    if (_level == MaskLevel.p0) return 0.7;
    final penalty = (_peekCount / total).clamp(0.0, 0.5);
    final baseScore = switch (_level) {
      MaskLevel.p0 => 0.7,
      MaskLevel.p25 => 0.80,
      MaskLevel.p50 => 0.88,
      MaskLevel.p75 => 0.94,
      MaskLevel.p100 => 1.0,
    };
    return (baseScore - penalty * 0.6).clamp(0.4, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final maskedSet = _engine.maskedIndicesFor(_level);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final lvl in MaskLevel.values)
              ChoiceChip(
                label: Text(lvl.label),
                selected: _level == lvl,
                onSelected: (_) => _selectLevel(lvl),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _level == MaskLevel.p0
              ? 'Đọc to câu gốc vài lần, sau đó tăng mức ẩn dần.'
              : 'Đọc nhẩm lại và chạm vào chỗ trống để hé xem nếu quên.',
          style: TextStyle(color: palette.textSecondary, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 6,
              runSpacing: 10,
              children: [
                for (final token in _engine.tokens)
                  _buildTokenChip(token.index, token.leadingPunct, token.word,
                      token.trailingPunct, maskedSet, palette),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  final nextIdx = (_level.index + 1).clamp(0, MaskLevel.values.length - 1);
                  _selectLevel(MaskLevel.values[nextIdx]);
                },
                icon: const Icon(Icons.visibility_off_outlined),
                label: Text(
                  _level == MaskLevel.p100 ? 'Đã ẩn 100%' : 'Ẩn thêm',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => widget.onComplete(_estimateAccuracy()),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Đánh giá SRS'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTokenChip(
    int index,
    String leadingPunct,
    String word,
    String trailingPunct,
    Set<int> maskedSet,
    AppPalette palette,
  ) {
    final fontSize = 19 * widget.fontScale;
    final isMasked = maskedSet.contains(index) && !_peekedIndices.contains(index);
    final isPeeked = maskedSet.contains(index) && _peekedIndices.contains(index);

    if (word.isEmpty) {
      return Text(
        leadingPunct,
        style: TextStyle(fontSize: fontSize, color: palette.textPrimary),
      );
    }

    if (!isMasked) {
      if (!isPeeked) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            '$leadingPunct$word$trailingPunct',
            style: TextStyle(
              fontSize: fontSize,
              height: 1.4,
              color: palette.textPrimary,
            ),
          ),
        );
      }

      return Semantics(
        button: true,
        excludeSemantics: true,
        label: '$word, đang hé xem, chạm để ẩn lại',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _peekedIndices.remove(index)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                '$leadingPunct$word$trailingPunct',
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1.4,
                  color: palette.accent,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: palette.accent,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final placeholder = ProgressiveMaskingEngine.placeholderForWord(word);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Từ thứ ${index + 1} bị ẩn, chạm để hé xem',
      child: Material(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            setState(() {
              _peekedIndices.add(index);
              _peekCount++;
            });
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderControl),
              ),
              child: Text(
                '$leadingPunct$placeholder$trailingPunct',
                style: TextStyle(
                  fontSize: fontSize - 1,
                  color: palette.accent,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
