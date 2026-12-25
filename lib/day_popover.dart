import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_icon.dart';
import 'currency.dart';
import 'geometry.dart';
import 'models.dart';
import 'month_page.dart';
import 'store.dart';

/// Measured from reference recording open1.jpg (f67..f75) & close1.jpg (f147..f153):
/// - Strong ease-out with zero bounce/overshoot on open (~300 ms)
/// - Accelerating collapse on close (~230 ms)
const _openCurve = Cubic(0.18, 1.0, 0.32, 1.0);

/// Tap-to-open Rema day popover:
/// ONE continuous white silhouette (rounded card fused seamlessly with the
/// circular white collar around the selected day's black circle via exact
/// C1-tangent concave fillets), one soft diffused drop shadow, bottom-to-top
/// content fade wave on open, and top-to-bottom fade-out first on close.
class DayPopover extends StatelessWidget {
  const DayPopover({
    super.key,
    required this.anim,
    required this.geo,
    required this.date,
    required this.today,
    required this.renewals,
    required this.center,
    required this.screen,
    required this.topSafe,
    required this.store,
    required this.onClose,
    required this.onEdit,
    required this.onAdd,
  });

  final Animation<double> anim;
  final Geo geo;
  final DateTime date, today;
  final List<Renewal> renewals;
  final Offset center;
  final Size screen;
  final double topSafe;
  final AppStore store;
  final VoidCallback onClose, onAdd;
  final void Function(Subscription) onEdit;

  @override
  Widget build(BuildContext context) {
    final k = geo.k;
    final n = math.max(1, renewals.length);
    final shownRows = math.min(n, 5);

    // Match the Rema card width (~calendar body minus narrow side margin).
    final w = geo.w - 12 * k;
    final r = 14.5 * k;
    final ring = 4.0 * k;
    final collarR = r + ring; // 18.5 * k
    final filletMax = 13.5 * k;
    final cardRMax = 17.5 * k;

    // Card bottom sits cleanly above the neighboring day digits in the row.
    final cardBottom = center.dy - r - 2.5 * k;
    final maxH = math.max(96 * k, cardBottom - topSafe - 8);
    final headerH = 44.0 * k;
    final rowH = 36.0 * k;
    final listTopPad = 6.0 * k;
    final listBottomPad = 10.0 * k;
    final targetH = math.min(
      headerH + 1 + listTopPad + rowH * shownRows + listBottomPad,
      maxH,
    );

    final finalCx = (screen.width / 2)
        .clamp(w / 2 + 12.0, math.max(w / 2 + 12.0, screen.width - w / 2 - 12.0))
        .toDouble();

    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) {
        final v = anim.value;
        final closing = anim.status == AnimationStatus.reverse;
        final tau = 1 - v;
        final s = closing
            ? 1 - Curves.easeInCubic.transform(tau)
            : _openCurve.transform(v);

        final fw = collarR * 2 + 6 * k + (w - (collarR * 2 + 6 * k)) * s;
        final fh = 16 * k + (targetH - 16 * k) * math.pow(s, 1.12).toDouble();
        final rectCx = center.dx + (finalCx - center.dx) * s;
        final rect = Rect.fromLTWH(rectCx - fw / 2, cardBottom - fh, fw, fh);
        final cardR = cardRMax * (0.45 + 0.55 * s);
        final circleR = r * (0.9 + 0.1 * s);
        final cardOpacity = (s * 12.0).clamp(0.0, 1.0);
        final scrimOp = (0.14 * s).clamp(0.0, 0.14);

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: ColoredBox(
                  color: Color.fromRGBO(0, 0, 0, scrimOp),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _UnifiedBubblePainter(
                    rect: rect,
                    cardRadius: cardR,
                    cardOpacity: cardOpacity,
                    center: center,
                    circleR: circleR,
                    collarR: collarR,
                    filletMax: filletMax,
                    label: '${date.day}',
                    k: k,
                  ),
                ),
              ),
            ),
            Positioned(
              left: rect.left,
              top: rect.top,
              width: rect.width,
              height: rect.height,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(cardR),
                child: OverflowBox(
                  alignment: Alignment.bottomCenter,
                  minWidth: w,
                  maxWidth: w,
                  minHeight: targetH,
                  maxHeight: targetH,
                  child: IgnorePointer(
                    ignoring: v < 0.85,
                    child: _Content(
                      k: k,
                      w: w,
                      h: targetH,
                      headerH: headerH,
                      rowH: rowH,
                      listTopPad: listTopPad,
                      listBottomPad: listBottomPad,
                      v: v,
                      closing: closing,
                      date: date,
                      today: today,
                      renewals: renewals,
                      store: store,
                      onEdit: onEdit,
                      onAdd: onAdd,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Builds a single closed clockwise path combining the rounded card [rect] and
/// the circular collar `(center, collarR)` with independent left/right
/// C1-tangent concave fillets (so edge columns like Monday/Sunday still get a
/// smooth shoulder arc on the inner side and cleanly merge on the outer side).
Path _buildUnifiedBubblePath({
  required Rect rect,
  required double cardRadius,
  required Offset center,
  required double collarR,
  required double filletMax,
}) {
  final r = math.min(cardRadius, math.min(rect.width, rect.height) / 2);
  final dy0 = center.dy - rect.bottom; // positive: collar center below cardBottom

  if (dy0 >= collarR - 0.5) {
    final card = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
    final collar = Path()
      ..addOval(Rect.fromCircle(center: center, radius: collarR));
    return Path.combine(PathOperation.union, card, collar);
  }

  final minDx = math.sqrt(math.max(0.0, collarR * collarR - dy0 * dy0));
  final maxDxR = (rect.right - r) - center.dx;
  final maxDxL = center.dx - (rect.left + r);
  final hasRightFillet = maxDxR >= minDx + 0.6;
  final hasLeftFillet = maxDxL >= minDx + 0.6;

  // Ultra-early frame (both sides too narrow): clean union fallback.
  if (!hasRightFillet && !hasLeftFillet) {
    final card = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
    final collar = Path()
      ..addOval(Rect.fromCircle(center: center, radius: collarR));
    return Path.combine(PathOperation.union, card, collar);
  }

  double limitFor(double maxDx) {
    final lim = (maxDx * maxDx - minDx * minDx) / (2.0 * (collarR + dy0));
    return lim.clamp(0.0, filletMax);
  }

  final fR = hasRightFillet ? limitFor(maxDxR) : 0.0;
  final dyR = fR - dy0;
  final hypR = collarR + fR;
  final dxR = math.sqrt(math.max(0.0, hypR * hypR - dyR * dyR));
  final thetaR = hasRightFillet
      ? math.atan2(dyR, dxR)
      : math.atan2(-dy0, minDx); // direct intersection angle on right

  final fL = hasLeftFillet ? limitFor(maxDxL) : 0.0;
  final dyL = fL - dy0;
  final hypL = collarR + fL;
  final dxL = math.sqrt(math.max(0.0, hypL * hypL - dyL * dyL));
  final thetaL = hasLeftFillet
      ? math.atan2(dyL, dxL)
      : math.atan2(-dy0, minDx); // direct intersection angle on left

  // Right/left edge cases: build exact inner-fillet bridge + union the card
  // corner cleanly so there is NEVER a pinch notch on Monday or Sunday.
  if (!hasRightFillet || !hasLeftFillet) {
    final card = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
    final collar = Path()
      ..addOval(Rect.fromCircle(center: center, radius: collarR));
    Path base = Path.combine(PathOperation.union, card, collar);
    if (hasRightFillet && fR > 0.25) {
      // Fill the concave right shoulder triangle between cardBottom & collar.
      final wedge = Path()
        ..moveTo(center.dx + minDx - 0.5, rect.bottom - 0.5)
        ..lineTo(center.dx + dxR, rect.bottom - 0.5)
        ..lineTo(center.dx + dxR, rect.bottom)
        ..arcTo(
          Rect.fromCircle(
            center: Offset(center.dx + dxR, rect.bottom + fR),
            radius: fR,
          ),
          -math.pi / 2,
          thetaR - math.pi / 2,
          false,
        )
        ..lineTo(center.dx, center.dy)
        ..close();
      base = Path.combine(PathOperation.union, base, wedge);
    }
    if (hasLeftFillet && fL > 0.25) {
      final wedge = Path()
        ..moveTo(center.dx - minDx + 0.5, rect.bottom - 0.5)
        ..lineTo(center.dx - dxL, rect.bottom - 0.5)
        ..lineTo(center.dx - dxL, rect.bottom)
        ..arcTo(
          Rect.fromCircle(
            center: Offset(center.dx - dxL, rect.bottom + fL),
            radius: fL,
          ),
          -math.pi / 2,
          math.pi / 2 - thetaL, // positive: CW toward collar tangency
          false,
        )
        ..lineTo(center.dx, center.dy)
        ..close();
      base = Path.combine(PathOperation.union, base, wedge);
    }
    return base;
  }

  final path = Path();
  // Start at top-left after corner radius, go clockwise around the card.
  path.moveTo(rect.left + r, rect.top);
  path.lineTo(rect.right - r, rect.top);
  path.arcTo(
    Rect.fromCircle(center: Offset(rect.right - r, rect.top + r), radius: r),
    -math.pi / 2,
    math.pi / 2,
    false,
  );
  path.lineTo(rect.right, rect.bottom - r);
  path.arcTo(
    Rect.fromCircle(center: Offset(rect.right - r, rect.bottom - r), radius: r),
    0,
    math.pi / 2,
    false,
  );

  // Bottom edge right -> right concave fillet (counter-clockwise).
  path.lineTo(center.dx + dxR, rect.bottom);
  if (fR > 0.25) {
    path.arcTo(
      Rect.fromCircle(
        center: Offset(center.dx + dxR, rect.bottom + fR),
        radius: fR,
      ),
      -math.pi / 2,
      thetaR - math.pi / 2, // negative: CCW
      false,
    );
  }

  // Collar bottom arc: clockwise from thetaR to (pi - thetaL).
  final collarSweep = (math.pi - thetaL) - thetaR;
  path.arcTo(
    Rect.fromCircle(center: center, radius: collarR),
    thetaR,
    collarSweep,
    false,
  );

  // Left concave fillet (counter-clockwise) -> bottom edge left.
  if (fL > 0.25) {
    path.arcTo(
      Rect.fromCircle(
        center: Offset(center.dx - dxL, rect.bottom + fL),
        radius: fL,
      ),
      -thetaL,
      thetaL - math.pi / 2, // negative: CCW
      false,
    );
  }

  path.lineTo(rect.left + r, rect.bottom);
  path.arcTo(
    Rect.fromCircle(center: Offset(rect.left + r, rect.bottom - r), radius: r),
    math.pi / 2,
    math.pi / 2,
    false,
  );
  path.lineTo(rect.left, rect.top + r);
  path.arcTo(
    Rect.fromCircle(center: Offset(rect.left + r, rect.top + r), radius: r),
    math.pi,
    math.pi / 2,
    false,
  );
  path.close();
  return path;
}

class _UnifiedBubblePainter extends CustomPainter {
  _UnifiedBubblePainter({
    required this.rect,
    required this.cardRadius,
    required this.cardOpacity,
    required this.center,
    required this.circleR,
    required this.collarR,
    required this.filletMax,
    required this.label,
    required this.k,
  });

  final Rect rect;
  final double cardRadius, cardOpacity, circleR, collarR, filletMax, k;
  final Offset center;
  final String label;

  @override
  void paint(Canvas c, Size size) {
    final shape = _buildUnifiedBubblePath(
      rect: rect,
      cardRadius: cardRadius,
      center: center,
      collarR: collarR,
      filletMax: filletMax,
    );

    if (cardOpacity > 0.01) {
      // Single soft diffused drop shadow around the ENTIRE unified silhouette.
      c.save();
      c.translate(0, 4.0 * k);
      c.drawPath(
        shape,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, 0.14 * cardOpacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 11.0 * k),
      );
      c.restore();

      c.drawPath(
        shape,
        Paint()
          ..color = Color.fromRGBO(255, 255, 255, cardOpacity)
          ..isAntiAlias = true,
      );
    }

    // Crisp black selected day circle centered inside the white collar.
    c.drawCircle(center, circleR, Paint()..color = kInk);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white,
          fontSize: 12.5 * k,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_UnifiedBubblePainter o) =>
      o.rect != rect ||
      o.cardRadius != cardRadius ||
      o.cardOpacity != cardOpacity ||
      o.center != center ||
      o.circleR != circleR ||
      o.label != label;
}

class _Content extends StatelessWidget {
  const _Content({
    required this.k,
    required this.w,
    required this.h,
    required this.headerH,
    required this.rowH,
    required this.listTopPad,
    required this.listBottomPad,
    required this.v,
    required this.closing,
    required this.date,
    required this.today,
    required this.renewals,
    required this.store,
    required this.onEdit,
    required this.onAdd,
  });

  final double k, w, h, headerH, rowH, listTopPad, listBottomPad, v;
  final bool closing;
  final DateTime date, today;
  final List<Renewal> renewals;
  final AppStore store;
  final void Function(Subscription) onEdit;
  final VoidCallback onAdd;

  /// Bottom-to-top stagger on open (matching f72..f75),
  /// top-to-bottom fade-out first on close (matching f147..f149).
  double _itemOpacity(int index, int count) {
    // slot 0 = header (top), slots 1..count = rows top->bottom
    if (!closing) {
      final fromBottom = count - index; // bottom row = 0, header = count
      final step = 0.055;
      final start = (0.58 + fromBottom * step).clamp(0.58, 0.80);
      final span = 1.0 - start;
      return ((v - start) / math.max(0.08, span)).clamp(0.0, 1.0);
    } else {
      final tau = 1.0 - v;
      final step = 0.045;
      final start = (index * step).clamp(0.0, 0.2);
      return (1.0 - (tau - start) / 0.24).clamp(0.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = store.totalOf(renewals);
    final isPaid = date.isBefore(today);
    final count = renewals.length;
    final headerOp = _itemOpacity(0, count);

    final titleStyle = TextStyle(
      color: const Color(0xFF1C1C1E),
      fontSize: 15 * k,
      fontWeight: FontWeight.w600,
      height: 1,
    );
    final totalStyle = TextStyle(
      color: kInk,
      fontSize: 16 * k,
      fontWeight: FontWeight.w700,
      height: 1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final nameStyle = TextStyle(
      color: const Color(0xFF1C1C1E),
      fontSize: 14 * k,
      fontWeight: FontWeight.w500,
      height: 1,
    );
    final priceStyle = TextStyle(
      color: const Color(0xFF68686E),
      fontSize: 14 * k,
      fontWeight: FontWeight.w400,
      height: 1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return SizedBox(
      width: w,
      height: h,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Opacity(
            opacity: headerOp,
            child: Column(
              children: [
                SizedBox(
                  height: headerH,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16 * k),
                    child: Row(
                      children: [
                        Text('${date.month}月${date.day}日', style: titleStyle),
                        if (renewals.isNotEmpty && isPaid) ...[
                          SizedBox(width: 6 * k),
                          Container(
                            width: 6 * k,
                            height: 6 * k,
                            decoration: const BoxDecoration(
                              color: kPaid,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (renewals.isNotEmpty)
                          Text(fmtMoney(total), style: totalStyle),
                      ],
                    ),
                  ),
                ),
                Container(
                  height: 1,
                  color: const Color(0xFFF0F0F4),
                  margin: EdgeInsets.symmetric(horizontal: 16 * k),
                ),
              ],
            ),
          ),
          Expanded(
            child: renewals.isEmpty
                ? Opacity(
                    opacity: _itemOpacity(1, 1),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16 * k),
                      child: Row(
                        children: [
                          Text('当天没有扣费',
                              style: nameStyle.copyWith(color: kGrey)),
                          const Spacer(),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onAdd,
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 8 * k),
                              child: Text(
                                '+ 添加订阅',
                                style: nameStyle.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: kInk,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(
                      top: listTopPad,
                      bottom: listBottomPad,
                    ),
                    physics: const ClampingScrollPhysics(),
                    itemCount: count,
                    itemBuilder: (_, i) {
                      final r = renewals[i];
                      return Opacity(
                        opacity: _itemOpacity(i + 1, count),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onEdit(r.sub),
                          child: SizedBox(
                            height: rowH,
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16 * k),
                              child: Row(
                                children: [
                                  BrandIcon(
                                    brand: r.sub.brand,
                                    name: r.sub.name,
                                    color: r.sub.color,
                                    letter: r.sub.letter,
                                    size: 23 * k,
                                  ),
                                  SizedBox(width: 11 * k),
                                  Expanded(
                                    child: Text(
                                      r.sub.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: nameStyle,
                                    ),
                                  ),
                                  Text(
                                    fmtIn(r.sub.amount, r.sub.currency),
                                    style: priceStyle,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
