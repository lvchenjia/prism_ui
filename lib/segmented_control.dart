import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/button.dart';
import 'package:prism_ui/card_surface.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/measure.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/press_surface.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/text_style.dart';
import 'package:prism_ui/typography.dart';

const _slideDuration = Duration(milliseconds: 250);
const _slideCurve = Curves.easeOutCubic;

class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.size,
    this.stretches = false,
  }) : assert(!stretches || size != null, 'only a sized control stretches');

  static const double _inset = 4;
  static const double _sizedInset = 2;
  static int _labelInsetOf(TonalButtonSize size) =>
      size == TonalButtonSize.compact ? 10 : 14;

  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  /// Stands as tall as this button size, each segment as wide as its label.
  final TonalButtonSize? size;

  /// Shares the width it is given equally among the segments at [size]'s
  /// height, where a sized control fits each segment to its label.
  final bool stretches;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final count = segments.length;
    final index = segments.indexWhere((segment) => segment.$1 == value);
    final size = this.size;
    final labelStyle = size == TonalButtonSize.compact
        ? AppTextStyle.footnote
        : AppTextStyle.subheadline;
    TextStyle styleOf({required bool emphasized}) {
      final style = labelStyle.of(context, emphasized: emphasized);
      return size == null ? style : style.toTabular;
    }

    final inset = size == null ? _inset : _sizedInset;
    List<int>? widths;
    if (size != null && !stretches) {
      final measure = MeasureScope.of(context);
      final style = styleOf(emphasized: true);
      widths = [
        for (final (_, label) in segments)
          measure.computeTextSize(Text(label, style: style)).width.ceil() +
              2 * _labelInsetOf(size),
      ];
    }
    final shares = widths ?? List.filled(count, 1);
    final whole = shares.fold(0, (sum, share) => sum + share);
    final starts = <double>[];
    var offset = 0;
    for (final share in shares) {
      starts.add(whole > 0 ? offset / whole : 0);
      offset += share;
    }

    double overlapOf(Rect? span, int segmentIndex) {
      if (span == null || whole == 0 || shares[segmentIndex] == 0) {
        return 0;
      }
      final segLeft = starts[segmentIndex];
      final segWidth = shares[segmentIndex] / whole;
      final segRight = segLeft + segWidth;
      final overlap =
          math.min(span.right, segRight) - math.max(span.left, segLeft);
      return (overlap / segWidth).clamp(0.0, 1.0);
    }

    Widget segment(T option, String label, double overlap) => PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.full,
      look: option == value ? PressLook.none : PressLook.ink,
      ringStandsOff: option == value,
      selected: option == value,
      childFills: true,
      // A null onPressed would unfocus the selected segment.
      onPressed: option == value ? () {} : () => onChanged(option),
      child: Center(
        child: DefaultTextStyle(
          style: styleOf(emphasized: option == value).copyWith(
            color: Color.lerp(
              colorScheme.onSurfaceVariant,
              colorScheme.onPrimary,
              overlap,
            ),
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
    final thumb = DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.primary,
        shape: AppShape.full,
      ),
    );
    Widget buildContent(Rect? span, Widget? thumbChild) => Stack(
      children: [
        if (span != null && thumbChild != null)
          Align(
            alignment: AlignmentDirectional(
              span.width < 1 ? 2 * span.left / (1 - span.width) - 1 : 0,
              0,
            ),
            child: FractionallySizedBox(
              widthFactor: span.width,
              heightFactor: 1,
              child: thumbChild,
            ),
          ),
        Row(
          children: [
            for (final (i, (option, label)) in segments.indexed)
              Expanded(
                flex: shares[i],
                child: segment(option, label, overlapOf(span, i)),
              ),
          ],
        ),
      ],
    );

    return Container(
      width: widths == null ? null : whole + 2 * inset,
      height: size?.button ?? viewSwitcherHeight,
      padding: EdgeInsets.all(inset),
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(colorScheme),
        shape: AppShape.full,
      ),
      child: index >= 0
          ? TweenAnimationBuilder<Rect?>(
              tween: RectTween(
                end: Rect.fromLTWH(starts[index], 0, shares[index] / whole, 1),
              ),
              duration: context.motionDuration(_slideDuration),
              curve: _slideCurve,
              builder: (context, span, child) => buildContent(span, child),
              child: thumb,
            )
          : buildContent(null, null),
    );
  }
}
