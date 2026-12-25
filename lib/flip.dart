import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'geometry.dart';
import 'month_page.dart';

/// Timeline (ms) measured from the reference recording (flip_b / flip_c, 30 fps):
///  0..540   paper rolls up from the bottom edge, ease-in-out
///  540..710 rolled sheet collapses back behind the spiral rings
///  755..    changed amount digits roll (delayed), 45 ms stagger, 230 ms each
const double kRollMs = 540;
const double kPaperMs = 710;
const double kDigitStartMs = 755;
const double kDigitMs = 230;
const double kDigitStaggerMs = 45;
const double kTotalMs = 1120;

double smoothstep(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double lerpD(double a, double b, double t) => a + (b - a) * t;

const _rollCurve = Cubic(0.45, 0.0, 0.25, 1.0);

/// Paints the paper-roll page flip on top of the stage.
/// [oldImg] is the page that rolls away, [newImg] the page being revealed.
class FlipPainter extends CustomPainter {
  FlipPainter({
    required this.ctrl,
    required this.oldImg,
    required this.newImg,
    required this.geo,
    required this.cardLeft,
    required this.cardTop,
    required this.forward,
  }) : super(repaint: ctrl);

  final Animation<double> ctrl;
  final ui.Image oldImg, newImg;
  final Geo geo;
  final double cardLeft, cardTop;
  final bool forward;

  double get _w => geo.w;
  double get _h => geo.h;

  void _full(Canvas c, ui.Image img, {Rect? srcLogical, Rect? dstLogical}) {
    final sx = img.width / _w, sy = img.height / _h;
    final s = srcLogical ?? Rect.fromLTWH(0, 0, _w, _h);
    final d = dstLogical ?? s;
    c.drawImageRect(
        img,
        Rect.fromLTRB(s.left * sx, s.top * sy, s.right * sx, s.bottom * sy),
        d,
        Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  void paint(Canvas c, Size size) {
    final ms = ctrl.value * kTotalMs;
    final pt = forward ? math.min(ms, kPaperMs) : math.max(kPaperMs - ms, 0.0);
    c.save();
    c.translate(cardLeft, cardTop);
    if (pt <= 0.01) {
      _full(c, oldImg);
    } else if (pt >= kPaperMs - 0.01) {
      _full(c, newImg);
    } else if (pt <= kRollMs) {
      _roll(c, _rollCurve.transform(pt / kRollMs));
    } else {
      _collapse(c, (pt - kRollMs) / (kPaperMs - kRollMs));
    }
    c.restore();
  }

  static const _paperTop = Color(0xFFF7F7FA);
  static const _paperMid = Color(0xFFDFDFE5);
  static const _rollLow = Color(0xFFC2C2CA);

  void _roll(Canvas c, double p) {
    final f = geo.k, W = _w, H = _h;
    final ry = lerpD(H, -55 * f, p);
    final t = f * (12 + 52 * smoothstep(0.05, 0.7, p) - 24 * smoothstep(0.85, 1, p));
    var tilt = 24 * f * math.min(1.0, p / 0.15) * (1 - smoothstep(0.3, 0.62, p));
    tilt = math.min(tilt, t * 0.9);
    final len = 45 * f * smoothstep(0.55, 0.85, p);
    final sq = 45 * f * math.min(1.0, p / 0.15);
    final ang = math.atan(-tilt / W);

    // 1. new page, revealed below the roller
    c.save();
    c.clipRect(Rect.fromLTRB(-4, ry, W + 4, H + 4000));
    _full(c, newImg);
    c.restore();

    // 2. old page above the roller; the strip nearest to it is foreshortened
    c.save();
    c.clipRect(Rect.fromLTRB(-4, -4000, W + 4, ry));
    final sr = ry + 0.2833 * sq;
    final zoneStart = sr - sq;
    if (zoneStart > 0) {
      _full(c, oldImg,
          srcLogical: Rect.fromLTRB(0, 0, W, math.min(zoneStart, H)));
    }
    if (sq > 0.5) {
      const n = 24;
      double d(double u) => u - 0.85 * u * u * u / 3;
      for (var i = 0; i < n; i++) {
        final u0 = i / n, u1 = (i + 1) / n;
        var s0 = zoneStart + sq * u0, s1 = zoneStart + sq * u1;
        if (s1 <= 0 || s0 >= H) continue;
        final dy0 = zoneStart + sq * d(u0), dy1 = zoneStart + sq * d(u1);
        s0 = s0.clamp(0.0, H);
        s1 = s1.clamp(0.0, H);
        _full(c, oldImg,
            srcLogical: Rect.fromLTRB(0, s0, W, s1),
            dstLogical: Rect.fromLTRB(0, dy0, W, dy1 + 0.6));
      }
    }
    c.restore();

    // 3. roller (+ the paper lying on top of the old page once it lifts)
    c.save();
    c.translate(W / 2, ry);
    c.rotate(ang);
    final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(-W / 2, -t / 2, W, t), Radius.circular(math.min(t / 2, 9 * f)));
    final sh = 0.24 * smoothstep(0.02, 0.25, p) * (1 - 0.5 * smoothstep(0.7, 1, p));
    c.drawRect(
        Rect.fromLTWH(-W / 2, t / 2 - 1, W, 16 * f),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, t / 2), Offset(0, t / 2 + 16 * f), [
            Color.fromRGBO(0, 0, 0, sh),
            const Color(0x00000000),
          ]));
    if (len > 0.5) {
      final flap = RRect.fromRectAndCorners(
          Rect.fromLTWH(-W / 2, -t / 2 - len, W, len + 2),
          topLeft: Radius.circular(10 * f),
          topRight: Radius.circular(10 * f));
      c.drawShadow(Path()..addRRect(flap), const Color(0xFF000000), 5, false);
      c.drawRRect(
          flap,
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, -t / 2 - len), Offset(0, -t / 2),
                [_paperTop, _paperMid]));
    }
    c.drawShadow(Path()..addRRect(band), const Color(0xFF000000), 3, false);
    c.drawRRect(
        band,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, -t / 2), Offset(0, t / 2),
              [_paperTop, const Color(0xFFDDDDE2), const Color(0xFFC8C8CE), _rollLow],
              [0, 0.35, 0.8, 1]));
    c.restore();

    // Once the roller clears above the spiral rings, keep rings in front
    // so the transition into collapse has no layer pop (flip_b f69..f75).
    if (ry < 18 * f) {
      RingsPainter(f).paint(c, Size(W, _h));
    }
  }

  void _collapse(Canvas c, double q) {
    final f = geo.k, W = _w;
    _full(c, newImg);
    final a = lerpD(-120 * f, 6 * f, Curves.easeIn.transform(q));
    final b = lerpD(-35 * f, 14 * f, Curves.easeInOut.transform(q));
    final op = 1 - smoothstep(0.7, 1, q);
    if (op <= 0 || b - a < 1) return;
    final rollH = lerpD(40 * f, 8 * f, q);
    final r = RRect.fromRectAndCorners(Rect.fromLTRB(0, a, W, b),
        topLeft: Radius.circular(10 * f),
        topRight: Radius.circular(10 * f),
        bottomLeft: Radius.circular(math.min(rollH / 2, 8 * f)),
        bottomRight: Radius.circular(math.min(rollH / 2, 8 * f)));
    c.saveLayer(Rect.fromLTRB(-40, a - 40, W + 40, b + 40),
        Paint()..color = Color.fromRGBO(0, 0, 0, op));
    c.drawShadow(Path()..addRRect(r), const Color(0xFF000000), 4, false);
    final fr = (rollH / (b - a)).clamp(0.12, 1.0);
    c.drawRRect(
        r,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, a), Offset(0, b),
              [_paperTop, _paperMid, _rollLow], [0, 1 - fr, 1]));
    c.restore();
    // Draw the 12 silver spiral rings in front of the collapsing sheet.
    RingsPainter(f).paint(c, Size(W, _h));
  }

  @override
  bool shouldRepaint(FlipPainter o) =>
      o.oldImg != oldImg || o.newImg != newImg || o.forward != forward;
}
