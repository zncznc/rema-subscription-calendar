import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'currency.dart';
import 'flip.dart';
import 'geometry.dart';
import 'models.dart';
import 'month_page.dart';
import 'store.dart';

const _m3Decel = Cubic(0.05, 0.7, 0.1, 1.0);
const _m3Accel = Cubic(0.3, 0.0, 0.8, 0.15);

String summaryLabel(int m, SummaryKind k) => switch (k) {
      SummaryKind.remaining => '本月剩余待付',
      SummaryKind.due => '$m月应付',
      SummaryKind.paid => '$m月已付',
    };

/// Amount block + desk calendar with the paper-roll month flip.
class HomeStage extends StatefulWidget {
  const HomeStage({
    super.key,
    required this.store,
    required this.geo,
    required this.today,
    required this.viewMonth,
    required this.screenW,
    required this.onDayTap,
  });

  final AppStore store;
  final Geo geo;
  final DateTime today;
  final ValueNotifier<DateTime> viewMonth;
  final double screenW;
  final void Function(DateTime date, Offset globalCenter) onDayTap;

  @override
  State<HomeStage> createState() => HomeStageState();
}

class HomeStageState extends State<HomeStage> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: Duration(milliseconds: kTotalMs.round()));
  final _curKey = GlobalKey(), _tgtKey = GlobalKey();

  late int _y = widget.viewMonth.value.year, _m = widget.viewMonth.value.month;
  int? _ty, _tm;
  bool _busy = false, _animating = false, _forward = true;
  ui.Image? _imgCur, _imgTgt;
  MonthSummary? _from, _to;

  @override
  void dispose() {
    _ctrl.dispose();
    _imgCur?.dispose();
    _imgTgt?.dispose();
    super.dispose();
  }

  DateTime get shown => DateTime(_y, _m);

  void jumpTo(DateTime d) {
    if (_busy) return;
    setState(() {
      _y = d.year;
      _m = d.month;
    });
    widget.viewMonth.value = DateTime(_y, _m);
  }

  Future<void> flipBy(int delta) async {
    final d = DateTime(_y, _m + delta);
    await flipTo(d.year, d.month);
  }

  Future<void> flipTo(int y, int m) async {
    if (y == _y && m == _m) return;
    final fwd = DateTime(y, m).isAfter(DateTime(_y, _m));
    if (widget.store.motionStyle == MotionStyle.material) {
      if (_animating) return;
      HapticFeedback.selectionClick();
      setState(() {
        _forward = fwd;
        _y = y;
        _m = m;
      });
      widget.viewMonth.value = DateTime(_y, _m);
      return;
    }
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _forward = fwd;
      _ty = y;
      _tm = m;
      _from = widget.store.summary(_y, _m, widget.today);
      _to = widget.store.summary(y, m, widget.today);
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    Future<ui.Image> grab(GlobalKey k) =>
        (k.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: dpr);
    final cur = await grab(_curKey);
    final tgt = await grab(_tgtKey);
    if (!mounted) return;
    setState(() {
      _imgCur = cur;
      _imgTgt = tgt;
      _animating = true;
    });
    await _ctrl.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _y = _ty!;
      _m = _tm!;
      _ty = _tm = null;
      _animating = false;
      _busy = false;
      _imgCur?.dispose();
      _imgTgt?.dispose();
      _imgCur = _imgTgt = null;
    });
    widget.viewMonth.value = DateTime(_y, _m);
  }

  Offset _cardOrigin() => Offset((widget.screenW - widget.geo.w) / 2, widget.geo.topExtra);

  Offset globalCenterOf(DateTime date) {
    final idx = daysBetween(gridStartOf(_y, _m), date);
    final local = _cardOrigin() + widget.geo.cellCenter(idx ~/ 7, idx % 7);
    return (context.findRenderObject()! as RenderBox).localToGlobal(local);
  }

  Widget _page(int y, int m, {required bool live}) => MonthPage(
        year: y,
        month: m,
        geo: widget.geo,
        store: widget.store,
        today: widget.today,
        onPrev: live ? () => flipBy(-1) : null,
        onNext: live ? () => flipBy(1) : null,
        onTitle: live ? () => flipTo(widget.today.year, widget.today.month) : null,
        onDayTap: live
            ? (d) => widget.onDayTap(d, globalCenterOf(d))
            : null,
      );

  @override
  Widget build(BuildContext context) {
    final geo = widget.geo, k = geo.k;
    final o = _cardOrigin();
    final cardRect = Rect.fromLTWH(o.dx, o.dy, geo.w, geo.h);
    final idleSummary = widget.store.summary(_y, _m, widget.today);
    final isMaterial = widget.store.motionStyle == MotionStyle.material;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -300) flipBy(1);
        if (v > 300) flipBy(-1);
      },
      child: SizedBox(
        width: widget.screenW,
        height: geo.stageH,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: isMaterial && !_animating
                ? _MaterialAmountBlock(
                    geo: geo,
                    summary: idleSummary,
                    month: _m,
                    year: _y,
                    forward: _forward,
                  )
                : AnimatedBuilder(
                    animation: _ctrl,
                    builder: (_, _) => _AmountBlock(
                      geo: geo,
                      screenW: widget.screenW,
                      from: _animating ? _from! : idleSummary,
                      to: _animating ? _to! : idleSummary,
                      fromM: _m,
                      toM: _animating ? _tm! : _m,
                      ms: _animating ? _ctrl.value * kTotalMs : null,
                    ),
                  ),
          ),
          Positioned(
            left: cardRect.left,
            top: cardRect.top + geo.bodyTop,
            width: geo.w,
            height: geo.h - geo.bodyTop,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16 * k),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0x1A000000),
                      blurRadius: 18 * k,
                      offset: Offset(0, 6 * k)),
                  BoxShadow(
                      color: const Color(0x0D000000),
                      blurRadius: 2 * k,
                      offset: Offset(0, 1 * k)),
                ],
              ),
            ),
          ),
          if (!isMaterial && _ty != null && !_animating)
            Positioned.fromRect(
              rect: cardRect,
              child: IgnorePointer(
                child: RepaintBoundary(
                    key: _tgtKey, child: _page(_ty!, _tm!, live: false)),
              ),
            ),
          Positioned.fromRect(
            rect: cardRect,
            child: isMaterial && !_animating
                ? ClipRect(
                    clipper: _CardStageClipper(geo.bodyTop),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 380),
                      reverseDuration: const Duration(milliseconds: 220),
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          ...previousChildren,
                          ?currentChild,
                        ],
                      ),
                      transitionBuilder: (child, animation) {
                        final isEntering =
                            child.key == ValueKey<String>('$_y-$_m');
                        final curve = isEntering ? _m3Decel : _m3Accel;
                        final curved =
                            CurvedAnimation(parent: animation, curve: curve);
                        final slide = Tween<Offset>(
                          begin: Offset(
                              isEntering
                                  ? (_forward ? 0.14 : -0.14)
                                  : (_forward ? -0.14 : 0.14),
                              0),
                          end: Offset.zero,
                        ).animate(curved);
                        final scale = Tween<double>(begin: 0.96, end: 1.0)
                            .animate(curved);
                        final fade = CurvedAnimation(
                          parent: animation,
                          curve: isEntering
                              ? const Interval(0.2, 1.0, curve: _m3Decel)
                              : const Interval(0.65, 1.0, curve: _m3Accel),
                        );
                        return FadeTransition(
                          opacity: fade,
                          child: SlideTransition(
                            position: slide,
                            child: ScaleTransition(
                              scale: scale,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey<String>('$_y-$_m'),
                        child: _page(_y, _m, live: true),
                      ),
                    ),
                  )
                : IgnorePointer(
                    ignoring: _busy,
                    child: Opacity(
                      opacity: _animating ? 0 : 1,
                      child: RepaintBoundary(
                          key: _curKey, child: _page(_y, _m, live: true)),
                    ),
                  ),
          ),
          if (_animating)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: FlipPainter(
                    ctrl: _ctrl,
                    oldImg: _forward ? _imgCur! : _imgTgt!,
                    newImg: _forward ? _imgTgt! : _imgCur!,
                    geo: geo,
                    cardLeft: cardRect.left,
                    cardTop: cardRect.top,
                    forward: _forward,
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _CardStageClipper extends CustomClipper<Rect> {
  const _CardStageClipper(this.topPad);
  final double topPad;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-28, -topPad, size.width + 28, size.height + 24);

  @override
  bool shouldReclip(_CardStageClipper oldClipper) => oldClipper.topPad != topPad;
}

class _MaterialAmountBlock extends StatelessWidget {
  const _MaterialAmountBlock({
    required this.geo,
    required this.summary,
    required this.month,
    required this.year,
    required this.forward,
  });

  final Geo geo;
  final MonthSummary summary;
  final int month, year;
  final bool forward;

  @override
  Widget build(BuildContext context) {
    final k = geo.k;
    final style = TextStyle(
      color: kInk,
      fontSize: 34 * k,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6 * k,
      height: 1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final lStyle = TextStyle(
      color: kGrey,
      fontSize: 10.5 * k,
      fontWeight: FontWeight.w500,
      height: 1,
    );
    final amountText = fmtMoney(summary.usd);
    final lbl = summaryLabel(month, summary.kind);
    final key = ValueKey<String>('$year-$month-$amountText');

    Widget sharedAxisY(Widget child, Animation<double> anim, Key targetKey) {
      final entering = child.key == targetKey;
      final curved =
          CurvedAnimation(parent: anim, curve: entering ? _m3Decel : _m3Accel);
      final slide = Tween<Offset>(
        begin: Offset(0, entering ? (forward ? 0.32 : -0.32) : (forward ? -0.32 : 0.32)),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: slide, child: child),
      );
    }

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: geo.topExtra + geo.amountCy - 22 * k,
          height: 44 * k,
          child: ClipRect(
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 340),
                reverseDuration: const Duration(milliseconds: 200),
                transitionBuilder: (child, anim) => sharedAxisY(child, anim, key),
                child: Text(amountText, key: key, style: style),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: geo.topExtra + geo.labelCy - 9 * k,
          height: 18 * k,
          child: ClipRect(
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                reverseDuration: const Duration(milliseconds: 180),
                transitionBuilder: (child, anim) =>
                    sharedAxisY(child, anim, ValueKey<String>('lbl-$year-$month')),
                child: Text(
                  lbl,
                  key: ValueKey<String>('lbl-$year-$month'),
                  style: lStyle,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AmountBlock extends StatelessWidget {
  const _AmountBlock({
    required this.geo,
    required this.screenW,
    required this.from,
    required this.to,
    required this.fromM,
    required this.toM,
    required this.ms,
  });
  final Geo geo;
  final double screenW;
  final MonthSummary from, to;
  final int fromM, toM;
  final double? ms;

  @override
  Widget build(BuildContext context) {
    final k = geo.k;
    final a = ms == null ? fmtMoney(to.usd) : fmtMoney(from.usd);
    final b = fmtMoney(to.usd);
    final style = TextStyle(
      color: kInk,
      fontSize: 34 * k,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6 * k,
      height: 1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final lStyle = TextStyle(
        color: kGrey, fontSize: 10.5 * k, fontWeight: FontWeight.w500, height: 1);
    final t = ms;
    double oldOp = 1, newOp = 0;
    if (t != null) {
      oldOp = 1 - ((t - kDigitStartMs) / 100).clamp(0.0, 1.0);
      newOp = ((t - kDigitStartMs - 90) / 130).clamp(0.0, 1.0);
    }
    final lblA = summaryLabel(fromM, from.kind);
    final lblB = summaryLabel(toM, to.kind);
    return Stack(children: [
      Positioned(
        left: 0,
        right: 0,
        top: geo.topExtra + geo.amountCy - 24 * k,
        height: 48 * k,
        child: Center(
          child: RollingText(
            from: a,
            to: b,
            ms: t,
            style: style,
            countsDown: to.usd < from.usd,
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: geo.topExtra + geo.labelCy - 9 * k,
        height: 18 * k,
        child: Stack(alignment: Alignment.center, children: [
          if (t == null)
            Text(lblB, style: lStyle)
          else ...[
            Opacity(opacity: oldOp, child: Text(lblA, style: lStyle)),
            Opacity(opacity: newOp, child: Text(lblB, style: lStyle)),
          ],
        ]),
      ),
    ]);
  }
}

/// Digit wheel matching flip_c.jpg (f78..f86, SwiftUI numericText feel):
/// - Staggers ONLY changed characters left-to-right (45 ms apart, 230 ms each)
/// - Up when amount increases, down when amount decreases
/// - Subtle scale + vertical edge-fade dissolve via ShaderMask
class RollingText extends StatelessWidget {
  const RollingText({
    super.key,
    required this.from,
    required this.to,
    required this.ms,
    required this.style,
    this.countsDown = false,
  });

  final String from, to;
  final double? ms;
  final TextStyle style;
  final bool countsDown;

  static const _rollEase = Cubic(0.16, 1.0, 0.3, 1.0);

  @override
  Widget build(BuildContext context) {
    final n = from.length > to.length ? from.length : to.length;
    final a = from.padLeft(n), b = to.padLeft(n);
    final lh = style.fontSize! * 1.28;
    final dir = countsDown ? -1.0 : 1.0;
    final children = <Widget>[];
    var changedSlot = 0;

    for (var i = 0; i < n; i++) {
      final ca = a[i], cb = b[i];
      if (ca == cb) {
        children.add(
          SizedBox(height: lh, child: Center(child: Text(cb, style: style))),
        );
        continue;
      }

      final slot = changedSlot++;
      double r = 1;
      if (ms != null) {
        final raw =
            ((ms! - kDigitStartMs - slot * kDigitStaggerMs) / kDigitMs)
                .clamp(0.0, 1.0);
        r = _rollEase.transform(raw);
      }

      if (r >= 1) {
        children.add(
          SizedBox(height: lh, child: Center(child: Text(cb, style: style))),
        );
      } else if (r <= 0) {
        children.add(
          SizedBox(height: lh, child: Center(child: Text(ca, style: style))),
        );
      } else {
        final oldOp = (1.0 - r * 1.25).clamp(0.0, 1.0);
        final newOp = ((r - 0.1) / 0.75).clamp(0.0, 1.0);
        final oldScale = 1.0 - 0.12 * r;
        final newScale = 0.88 + 0.12 * r;

        children.add(
          SizedBox(
            height: lh,
            child: ClipRect(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00000000),
                    Color(0xFF000000),
                    Color(0xFF000000),
                    Color(0x00000000),
                  ],
                  stops: [0.0, 0.14, 0.86, 1.0],
                ).createShader(bounds),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(opacity: 0, child: Text(cb, style: style)),
                    Opacity(opacity: 0, child: Text(ca, style: style)),
                    Transform.translate(
                      offset: Offset(0, -lh * 0.85 * r * dir),
                      child: Transform.scale(
                        scale: oldScale,
                        child: Opacity(
                          opacity: oldOp,
                          child: Text(ca, style: style),
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, lh * 0.85 * (1 - r) * dir),
                      child: Transform.scale(
                        scale: newScale,
                        child: Opacity(
                          opacity: newOp,
                          child: Text(cb, style: style),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}
