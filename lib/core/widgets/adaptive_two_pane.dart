import 'dart:ui' show DisplayFeature, DisplayFeatureType;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Maximum width for modal bottom sheets on wide screens (iPad / Duo).
const BoxConstraints kAdaptiveSheetConstraints = BoxConstraints(maxWidth: 640);

/// Propagates the horizontal origin offset of a subtree relative to the
/// physical display so global [MediaQueryData.displayFeatures] bounds can be
/// converted accurately to local coordinates without a post-frame delay.
class AdaptiveLayoutScope extends InheritedWidget {
  const AdaptiveLayoutScope({
    super.key,
    required this.originX,
    required super.child,
  });

  final double originX;

  static double originXOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AdaptiveLayoutScope>();
    return scope?.originX ?? 0;
  }

  @override
  bool updateShouldNotify(AdaptiveLayoutScope oldWidget) =>
      oldWidget.originX != originX;
}

/// Returns the first vertical hinge or fold display feature spanning the screen,
/// or `null` on single-screen devices (iPhone, iPad, desktop).
DisplayFeature? findVerticalHinge(BuildContext context) {
  final features = MediaQuery.maybeOf(context)?.displayFeatures ?? const [];
  for (final feature in features) {
    final isSeam =
        feature.type == DisplayFeatureType.hinge ||
        feature.type == DisplayFeatureType.fold;
    final bounds = feature.bounds;
    final isVertical = bounds.height >= bounds.width && bounds.left > 0;
    if (isSeam && isVertical) {
      return feature;
    }
  }
  return null;
}

/// Returns true when the current display reports a vertical hinge or fold.
bool hasVerticalHinge(BuildContext context) =>
    findVerticalHinge(context) != null;

/// Computes the local horizontal range `[left, right]` of a vertical hinge
/// within a widget of width [availableWidth], or `null` if the hinge does not
/// intersect this widget's bounds.
({double left, double right})? resolveLocalVerticalHinge({
  required BuildContext context,
  required double availableWidth,
}) {
  final feature = findVerticalHinge(context);
  if (feature == null) return null;
  final originX = AdaptiveLayoutScope.originXOf(context);
  final localLeft = feature.bounds.left - originX;
  final localRight = feature.bounds.right - originX;
  if (localLeft <= 0 || localRight >= availableWidth) {
    return null;
  }
  return (left: localLeft, right: localRight);
}

/// A responsive two-pane layout aware of both wide viewports (iPad landscape)
/// and dual-screen / foldable hinges (Microsoft Surface Duo, foldables).
///
/// Priority order:
/// 1. If a vertical hinge/fold intersects this widget, splits strictly around
///    the hinge bounds so no content renders beneath the seam.
/// 2. Else if `maxWidth >= breakpoint`, renders side-by-side panes separated
///    by a 1dp [VerticalDivider].
/// 3. Else renders [fallback] (or [startPane] if [fallback] is omitted).
class AdaptiveTwoPane extends StatelessWidget {
  const AdaptiveTwoPane({
    super.key,
    required this.startPane,
    required this.endPane,
    this.fallback,
    this.breakpoint = 820,
    this.startFlex = 5,
    this.endFlex = 6,
    this.showDivider = true,
  });

  final Widget startPane;
  final Widget endPane;
  final Widget? fallback;
  final double breakpoint;
  final int startFlex;
  final int endFlex;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final parentOriginX = AdaptiveLayoutScope.originXOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final hinge = resolveLocalVerticalHinge(
          context: context,
          availableWidth: width,
        );

        if (hinge != null) {
          final gapWidth = (hinge.right - hinge.left).clamp(
            0.0,
            double.infinity,
          );
          return Row(
            key: const ValueKey('adaptive_two_pane_hinge'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: hinge.left,
                child: AdaptiveLayoutScope(
                  originX: parentOriginX,
                  child: startPane,
                ),
              ),
              SizedBox(
                key: const ValueKey('adaptive_hinge_spacer'),
                width: gapWidth,
              ),
              Expanded(
                child: AdaptiveLayoutScope(
                  originX: parentOriginX + hinge.right,
                  child: endPane,
                ),
              ),
            ],
          );
        }

        if (width >= breakpoint) {
          final dividerWidth = showDivider ? 1.0 : 0.0;
          final totalFlex = startFlex + endFlex;
          final startWidth = (width - dividerWidth) * (startFlex / totalFlex);

          return Row(
            key: const ValueKey('adaptive_two_pane_wide'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: startFlex,
                child: AdaptiveLayoutScope(
                  originX: parentOriginX,
                  child: startPane,
                ),
              ),
              if (showDivider)
                VerticalDivider(width: 1, thickness: 1, color: palette.border),
              Expanded(
                flex: endFlex,
                child: AdaptiveLayoutScope(
                  originX: parentOriginX + startWidth + dividerWidth,
                  child: endPane,
                ),
              ),
            ],
          );
        }

        return fallback ?? startPane;
      },
    );
  }
}

/// Constrains single-pane content to [maxWidth] on wide screens, and keeps it
/// safely inside the left subscreen when spanned across a vertical hinge so
/// cards and dialogs never straddle the seam.
class AdaptiveSinglePane extends StatelessWidget {
  const AdaptiveSinglePane({
    super.key,
    required this.child,
    this.maxWidth = 800,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hinge = resolveLocalVerticalHinge(
          context: context,
          availableWidth: constraints.maxWidth,
        );
        if (hinge != null) {
          return Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: hinge.left, child: child),
          );
        }
        return Align(
          alignment: alignment,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );
      },
    );
  }
}
