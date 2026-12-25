import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class BrandInfo {
  const BrandInfo(this.key, this.label);
  final String key;
  final String label;
}

const brands = <BrandInfo>[
  BrandInfo('spotify', 'Spotify'),
  BrandInfo('netflix', 'Netflix'),
  BrandInfo('figma', 'Figma'),
  BrandInfo('notion', 'Notion'),
  BrandInfo('dropbox', 'Dropbox'),
  BrandInfo('googleone', 'Google One'),
  BrandInfo('youtube', 'YouTube'),
  BrandInfo('icloud', 'iCloud'),
  BrandInfo('chatgpt', 'ChatGPT'),
  BrandInfo('github', 'GitHub'),
  BrandInfo('adobe', 'Adobe'),
  BrandInfo('applemusic', 'Apple Music'),
  BrandInfo('custom', '自定义'),
];

const customColors = <int>[
  0xFF5B5BD6,
  0xFFFF6B4A,
  0xFF16A085,
  0xFF2D9CDB,
  0xFFE84393,
  0xFFF2A900,
  0xFF34495E,
  0xFF8E44AD,
];

/// Draws a simplified stand-in glyph for well known services.
class BrandIcon extends StatelessWidget {
  const BrandIcon(
      {super.key,
      required this.brand,
      required this.name,
      this.color = 0xFF5B5BD6,
      this.letter = '',
      this.size = 24});

  final String brand;
  final String name;
  final int color;
  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BrandPainter(brand, name, color, letter)),
      );
}

class _BrandPainter extends CustomPainter {
  _BrandPainter(this.brand, this.name, this.color, this.letter);
  final String brand, name, letter;
  final int color;

  void _text(Canvas c, String t, Offset center, double fs, Color col,
      {FontWeight w = FontWeight.w700, String? family}) {
    final tp = TextPainter(
      text: TextSpan(
          text: t,
          style: TextStyle(
              color: col,
              fontSize: fs,
              fontWeight: w,
              fontFamily: family,
              height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas c, Size sz) {
    final s = sz.width;
    final r = RRect.fromRectAndRadius(
        Offset.zero & sz, Radius.circular(s * 0.235));
    c.save();
    c.clipRRect(r);
    final p = Paint()..isAntiAlias = true;
    switch (brand) {
      case 'spotify':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFF1ED760));
        final a = Paint()
          ..color = const Color(0xFF0B0B0B)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 3; i++) {
          a.strokeWidth = s * (0.085 - i * 0.008);
          final w = s * (0.56 - i * 0.12);
          final y = s * (0.36 + i * 0.16);
          c.drawArc(Rect.fromCenter(center: Offset(s / 2, y + s * 0.2),
              width: w * 1.5, height: w * 1.1), math.pi * 1.2, math.pi * 0.6,
              false, a);
        }
      case 'netflix':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFF0B0B0B));
        final w = s * 0.17, h = s * 0.56, x0 = s * 0.3, y0 = s * 0.22;
        c.drawRect(Rect.fromLTWH(x0, y0, w, h), p..color = const Color(0xFFB20710));
        c.drawRect(Rect.fromLTWH(s - x0 - w, y0, w, h), p);
        final d = Path()
          ..moveTo(x0, y0)
          ..lineTo(x0 + w, y0)
          ..lineTo(s - x0, y0 + h)
          ..lineTo(s - x0 - w, y0 + h)
          ..close();
        c.drawPath(d, p..color = const Color(0xFFE50914));
      case 'figma':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFF1E1E1E));
        final u = s * 0.2, x0 = s * 0.3, y0 = s * 0.16;
        RRect cell(int col, int row, {bool leftRound = false, bool rightRound = false}) =>
            RRect.fromRectAndCorners(
              Rect.fromLTWH(x0 + col * u, y0 + row * u * 1.0, u, u),
              topLeft: Radius.circular(leftRound ? u / 2 : 0),
              bottomLeft: Radius.circular(leftRound ? u / 2 : 0),
              topRight: Radius.circular(rightRound ? u / 2 : 0),
              bottomRight: Radius.circular(rightRound ? u / 2 : 0),
            );
        c.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x0, y0, u, u),
                topLeft: Radius.circular(u / 2)),
            p..color = const Color(0xFFF24E1E));
        c.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x0 + u, y0, u, u),
                topRight: Radius.circular(u / 2)),
            p..color = const Color(0xFFFF7262));
        c.drawRRect(cell(0, 1, leftRound: true), p..color = const Color(0xFFA259FF));
        c.drawCircle(Offset(x0 + u * 1.5, y0 + u * 1.5), u / 2,
            p..color = const Color(0xFF1ABCFE));
        c.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x0, y0 + u * 2, u, u),
                topLeft: Radius.circular(u / 2),
                bottomLeft: Radius.circular(u / 2),
                bottomRight: Radius.circular(u / 2)),
            p..color = const Color(0xFF0ACF83));
      case 'notion':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFFFFFFFF));
        final b = RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.22, s * 0.2, s * 0.56, s * 0.6),
            Radius.circular(s * 0.07));
        c.drawRRect(
            b,
            Paint()
              ..color = const Color(0xFF111111)
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.06);
        _text(c, 'N', Offset(s / 2, s * 0.51), s * 0.38,
            const Color(0xFF111111), family: 'serif');
      case 'dropbox':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFF0061FF));
        final wp = Paint()..color = const Color(0xFFFFFFFF);
        void dia(double cx, double cy) {
          final w = s * 0.17, h = s * 0.13;
          c.drawPath(
              Path()
                ..moveTo(cx, cy - h)
                ..lineTo(cx + w, cy)
                ..lineTo(cx, cy + h)
                ..lineTo(cx - w, cy)
                ..close(),
              wp);
        }
        dia(s * 0.33, s * 0.34);
        dia(s * 0.67, s * 0.34);
        dia(s * 0.33, s * 0.58);
        dia(s * 0.67, s * 0.58);
        dia(s * 0.5, s * 0.72);
      case 'googleone':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFFFFFFFF));
        _text(c, '1', Offset(s * 0.5, s * 0.5), s * 0.62,
            const Color(0xFF4285F4));
        c.drawCircle(Offset(s * 0.25, s * 0.28), s * 0.06,
            p..color = const Color(0xFFEA4335));
        c.drawCircle(Offset(s * 0.75, s * 0.74), s * 0.06,
            p..color = const Color(0xFF34A853));
        c.drawCircle(Offset(s * 0.27, s * 0.74), s * 0.06,
            p..color = const Color(0xFFFBBC04));
      case 'youtube':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFFFFFFFF));
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(s * 0.14, s * 0.27, s * 0.72, s * 0.46),
                Radius.circular(s * 0.14)),
            p..color = const Color(0xFFFF0033));
        c.drawPath(
            Path()
              ..moveTo(s * 0.43, s * 0.38)
              ..lineTo(s * 0.43, s * 0.62)
              ..lineTo(s * 0.64, s * 0.5)
              ..close(),
            p..color = const Color(0xFFFFFFFF));
      case 'icloud':
        c.drawRect(
            Offset.zero & sz,
            p
              ..shader = const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF55B6FF), Color(0xFF1B6CF2)])
                  .createShader(Offset.zero & sz));
        p.shader = null;
        p.color = const Color(0xFFFFFFFF);
        c.drawCircle(Offset(s * 0.38, s * 0.55), s * 0.14, p);
        c.drawCircle(Offset(s * 0.52, s * 0.44), s * 0.18, p);
        c.drawCircle(Offset(s * 0.68, s * 0.56), s * 0.13, p);
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(s * 0.24, s * 0.52, s * 0.57, s * 0.17),
                Radius.circular(s * 0.085)),
            p);
      case 'chatgpt':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFF10A37F));
        final ring = Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.06;
        for (var i = 0; i < 3; i++) {
          c.save();
          c.translate(s / 2, s / 2);
          c.rotate(i * math.pi / 3);
          c.drawOval(
              Rect.fromCenter(center: Offset.zero, width: s * 0.26, height: s * 0.56),
              ring);
          c.restore();
        }
      case 'github':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFF181717));
        c.drawCircle(Offset(s / 2, s * 0.5), s * 0.3, p..color = const Color(0xFFFFFFFF));
        c.drawCircle(Offset(s / 2, s * 0.5), s * 0.12, p..color = const Color(0xFF181717));
        c.drawRect(Rect.fromLTWH(s * 0.45, s * 0.7, s * 0.1, s * 0.12),
            p..color = const Color(0xFFFFFFFF));
      case 'adobe':
        c.drawRect(Offset.zero & sz, p..color = const Color(0xFFEB1000));
        _text(c, 'A', Offset(s / 2, s * 0.52), s * 0.6, const Color(0xFFFFFFFF));
      case 'applemusic':
        c.drawRect(
            Offset.zero & sz,
            p
              ..shader = const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFF5E7A), Color(0xFFFA233B)])
                  .createShader(Offset.zero & sz));
        p.shader = null;
        _text(c, '♪', Offset(s / 2, s * 0.5), s * 0.62, const Color(0xFFFFFFFF));
      default:
        c.drawRect(Offset.zero & sz, p..color = Color(color));
        final ch = letter.trim().isNotEmpty
            ? letter.trim().characters.first.toUpperCase()
            : (name.trim().isEmpty
                ? '?'
                : name.trim().characters.first.toUpperCase());
        _text(c, ch, Offset(s / 2, s / 2), s * 0.52, const Color(0xFFFFFFFF));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_BrandPainter o) =>
      o.brand != brand ||
      o.name != name ||
      o.color != color ||
      o.letter != letter;
}
