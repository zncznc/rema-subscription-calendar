import 'package:material_ui/material_ui.dart';

import 'brand_icon.dart';
import 'geometry.dart';
import 'models.dart';
import 'store.dart';

const kInk = Color(0xFF111114);
const kGrey = Color(0xFF8E8E93);
const kPaid = Color(0xFF34C759);

DateTime gridStartOf(int year, int month) {
  final first = DateTime(year, month, 1);
  return DateTime(year, month, 1 - (first.weekday - 1));
}

/// One month of the desk calendar (rings, title, weekdays, 6x7 grid).
class MonthPage extends StatelessWidget {
  const MonthPage({
    super.key,
    required this.year,
    required this.month,
    required this.geo,
    required this.store,
    required this.today,
    this.onPrev,
    this.onNext,
    this.onTitle,
    this.onDayTap,
  });

  final int year, month;
  final Geo geo;
  final AppStore store;
  final DateTime today;
  final VoidCallback? onPrev, onNext, onTitle;
  final void Function(DateTime date)? onDayTap;

  @override
  Widget build(BuildContext context) {
    final k = geo.k;
    final map = store.renewalsOfMonth(year, month);
    final start = gridStartOf(year, month);
    final children = <Widget>[
      Positioned(
        left: 0,
        right: 0,
        top: geo.bodyTop,
        bottom: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(16 * k)),
        ),
      ),
      Positioned.fill(child: CustomPaint(painter: RingsPainter(k))),
      Positioned(
        left: 18.6 * k,
        top: 34 * k,
        height: 22 * k,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTitle,
          child: Center(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '$month月',
                    style: TextStyle(
                        color: kInk,
                        fontSize: 15 * k,
                        fontWeight: FontWeight.w700)),
                TextSpan(
                    text: '  $year',
                    style: TextStyle(
                        color: const Color(0xFF9A9AA0),
                        fontSize: 15 * k,
                        fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        ),
      ),
      Positioned(
        right: 8 * k,
        top: 30 * k,
        child: Row(children: [
          _Arrow(icon: Icons.chevron_left_rounded, k: k, onTap: onPrev),
          _Arrow(icon: Icons.chevron_right_rounded, k: k, onTap: onNext),
        ]),
      ),
    ];
    const wd = ['一', '二', '三', '四', '五', '六', '日'];
    for (var c = 0; c < 7; c++) {
      final o = geo.cellCenter(0, c);
      children.add(Positioned(
        left: o.dx - geo.colW / 2,
        width: geo.colW,
        top: 70 * k - 8 * k,
        height: 16 * k,
        child: Center(
          child: Text(wd[c],
              style: TextStyle(
                  fontSize: 9 * k,
                  color: const Color(0xFFA5A5AB),
                  fontWeight: FontWeight.w500)),
        ),
      ));
    }
    for (var i = 0; i < 42; i++) {
      final row = i ~/ 7, col = i % 7;
      final date = DateTime(start.year, start.month, start.day + i);
      final inMonth = date.month == month && date.year == year;
      final rs = inMonth ? (map[date.day] ?? const <Renewal>[]) : const <Renewal>[];
      final o = geo.cellCenter(row, col);
      children.add(Positioned(
        left: o.dx - geo.colW / 2,
        top: o.dy - geo.pitch / 2,
        width: geo.colW,
        height: geo.pitch,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(10 * k),
            onTap: inMonth ? () => onDayTap?.call(date) : null,
            child: _DayCell(
              k: k,
              date: date,
              inMonth: inMonth,
              renewals: rs,
              isToday: date == today,
              isPaid: date.isBefore(today),
            ),
          ),
        ),
      ));
    }
    return SizedBox(
      width: geo.w,
      height: geo.h,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.k, this.onTap});
  final IconData icon;
  final double k;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 30 * k,
            height: 30 * k,
            child: Icon(icon, size: 20 * k, color: kGrey),
          ),
        ),
      );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.k,
    required this.date,
    required this.inMonth,
    required this.renewals,
    required this.isToday,
    required this.isPaid,
  });
  final double k;
  final DateTime date;
  final bool inMonth, isToday, isPaid;
  final List<Renewal> renewals;

  @override
  Widget build(BuildContext context) {
    final num = Text('${date.day}',
        style: TextStyle(
            fontSize: 12.5 * k,
            fontWeight: FontWeight.w500,
            color: inMonth ? const Color(0xFF222226) : const Color(0xFFC9C9CF)));
    if (renewals.isEmpty) {
      if (isToday) {
        return Center(
          child: Container(
            width: 28 * k,
            height: 28 * k,
            alignment: Alignment.center,
            decoration:
                const BoxDecoration(color: kInk, shape: BoxShape.circle),
            child: Text('${date.day}',
                style: TextStyle(
                    fontSize: 12.5 * k,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFFFFFF))),
          ),
        );
      }
      return Center(child: num);
    }
    final shown = renewals.take(3).toList();
    final isz = 23 * k;
    final off = 5.5 * k;
    final span = off * (shown.length - 1);
    return Center(
      child: SizedBox(
        width: isz + span,
        height: isz + span,
        child: Stack(clipBehavior: Clip.none, children: [
          for (var i = shown.length - 1; i >= 0; i--)
            Positioned(
              left: off * i,
              bottom: off * i,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(isz * 0.25),
                  border: Border.all(
                      color: const Color(0xE6FFFFFF), width: 1.0 * k),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0x2E000000),
                        blurRadius: 3 * k,
                        offset: Offset(0, 1 * k))
                  ],
                ),
                child: BrandIcon(
                    brand: shown[i].sub.brand,
                    name: shown[i].sub.name,
                    color: shown[i].sub.color,
                    letter: shown[i].sub.letter,
                    size: isz),
              ),
            ),
          Positioned(
            right: -5 * k,
            bottom: -5 * k,
            child: _Badge(text: '${date.day}', k: k, dark: isToday),
          ),
          if (isPaid)
            Positioned(
              right: -3 * k,
              top: -3 * k,
              child: Container(
                width: 8 * k,
                height: 8 * k,
                decoration: BoxDecoration(
                  color: kPaid,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: const Color(0xFFFFFFFF), width: 1.4 * k),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.k, this.dark = false});
  final String text;
  final double k;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    if (dark) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 3.2 * k, vertical: 1 * k),
        decoration: BoxDecoration(
            color: kInk, borderRadius: BorderRadius.circular(6 * k)),
        child: Text(text,
            style: TextStyle(
                fontSize: 7.5 * k,
                color: const Color(0xFFFFFFFF),
                fontWeight: FontWeight.w700,
                height: 1.1)),
      );
    }
    final base = TextStyle(
        fontSize: 7.5 * k, fontWeight: FontWeight.w800, height: 1.1);
    return Stack(children: [
      Text(text,
          style: base.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.2 * k
                ..color = const Color(0xFFFFFFFF))),
      Text(text, style: base.copyWith(color: kInk)),
    ]);
  }
}

class RingsPainter extends CustomPainter {
  RingsPainter(this.k);
  final double k;
  @override
  void paint(Canvas c, Size s) {
    const n = 12;
    final first = 22 * k, last = s.width - 22 * k;
    for (var i = 0; i < n; i++) {
      final x = first + (last - first) * i / (n - 1);
      final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 11 * k), width: 5 * k, height: 22 * k),
          Radius.circular(2.5 * k));
      c.drawShadow(Path()..addRRect(r.shift(Offset(0.6 * k, 0.8 * k))),
          const Color(0xFF000000), 1.2 * k, false);
      c.drawRRect(
          r,
          Paint()
            ..shader = const LinearGradient(colors: [
              Color(0xFF9C9DA4),
              Color(0xFFF4F4F6),
              Color(0xFFB4B5BB)
            ], stops: [0, 0.5, 1])
                .createShader(r.outerRect));
      c.drawOval(
          Rect.fromCenter(
              center: Offset(x, 18.5 * k), width: 4.4 * k, height: 3.2 * k),
          Paint()..color = const Color(0xFF6E6F76));
    }
  }

  @override
  bool shouldRepaint(RingsPainter o) => o.k != k;
}
