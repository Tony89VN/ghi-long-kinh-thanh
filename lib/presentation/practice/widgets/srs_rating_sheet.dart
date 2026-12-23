import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/engines/srs_sm2_engine.dart';
import '../../../domain/models/srs_progress.dart';

class SrsRatingSheet extends StatelessWidget {
  const SrsRatingSheet({
    super.key,
    required this.currentProgress,
    required this.accuracy,
    required this.onRate,
  });

  final SrsProgress currentProgress;
  final double accuracy;
  final ValueChanged<ReviewRating> onRate;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final suggested = SrsSm2Engine.suggestRating(accuracy);
    final pct = (accuracy * 100).round();

    final ratingColors = {
      ReviewRating.again: (palette.error, palette.errorSoft),
      ReviewRating.hard: (palette.warning, palette.warningSoft),
      ReviewRating.good: (palette.info, palette.infoSoft),
      ReviewRating.easy: (palette.success, palette.successSoft),
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Bạn nhớ câu này đến mức nào?',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Độ chính xác phiên vừa rồi: $pct% • Gợi ý: ${suggested.label}',
              style: TextStyle(color: palette.textSecondary, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _RatingButton(
                    rating: ReviewRating.again,
                    intervalLabel: SrsSm2Engine.previewIntervalLabel(
                        currentProgress, ReviewRating.again),
                    isSuggested: ReviewRating.again == suggested,
                    fg: ratingColors[ReviewRating.again]!.$1,
                    bg: ratingColors[ReviewRating.again]!.$2,
                    onTap: () {
                      Navigator.of(context).pop();
                      onRate(ReviewRating.again);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RatingButton(
                    rating: ReviewRating.hard,
                    intervalLabel: SrsSm2Engine.previewIntervalLabel(
                        currentProgress, ReviewRating.hard),
                    isSuggested: ReviewRating.hard == suggested,
                    fg: ratingColors[ReviewRating.hard]!.$1,
                    bg: ratingColors[ReviewRating.hard]!.$2,
                    onTap: () {
                      Navigator.of(context).pop();
                      onRate(ReviewRating.hard);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _RatingButton(
                    rating: ReviewRating.good,
                    intervalLabel: SrsSm2Engine.previewIntervalLabel(
                        currentProgress, ReviewRating.good),
                    isSuggested: ReviewRating.good == suggested,
                    fg: ratingColors[ReviewRating.good]!.$1,
                    bg: ratingColors[ReviewRating.good]!.$2,
                    onTap: () {
                      Navigator.of(context).pop();
                      onRate(ReviewRating.good);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RatingButton(
                    rating: ReviewRating.easy,
                    intervalLabel: SrsSm2Engine.previewIntervalLabel(
                        currentProgress, ReviewRating.easy),
                    isSuggested: ReviewRating.easy == suggested,
                    fg: ratingColors[ReviewRating.easy]!.$1,
                    bg: ratingColors[ReviewRating.easy]!.$2,
                    onTap: () {
                      Navigator.of(context).pop();
                      onRate(ReviewRating.easy);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingButton extends StatelessWidget {
  const _RatingButton({
    required this.rating,
    required this.intervalLabel,
    required this.isSuggested,
    required this.fg,
    required this.bg,
    required this.onTap,
  });

  final ReviewRating rating;
  final String intervalLabel;
  final bool isSuggested;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semanticLabel =
        '${rating.label}, ôn lại sau $intervalLabel${isSuggested ? ', gợi ý' : ''}';
    return Semantics(
      button: true,
      selected: isSuggested,
      excludeSemantics: true,
      label: semanticLabel,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSuggested ? fg : fg.withValues(alpha: 0.45),
                  width: isSuggested ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSuggested) ...[
                        Icon(Icons.star_rounded, color: fg, size: 16),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          rating.label,
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isSuggested
                        ? 'Ôn sau $intervalLabel • Gợi ý'
                        : 'Ôn sau $intervalLabel',
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
