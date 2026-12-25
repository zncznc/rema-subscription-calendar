import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_icon.dart';
import 'currency.dart';
import 'geometry.dart';
import 'models.dart';
import 'month_page.dart';
import 'store.dart';

const _m3Decel = Cubic(0.05, 0.7, 0.1, 1.0);
const _m3Accel = Cubic(0.3, 0.0, 0.8, 0.15);
const _wd = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

/// Native Android Material Design 3 Container Transform day-detail card.
/// Morphs directly from the tapped day cell into a 28dp rounded elevated card,
/// uses M3 emphasized easing, fade-through inner content, and native ripples.
class MaterialDayCard extends StatelessWidget {
  const MaterialDayCard({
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
    final rowCount = math.min(math.max(1, renewals.length), 4);
    final headerH = 56.0;
    final summaryH = renewals.isEmpty ? 0.0 : 54.0;
    final listH = renewals.isEmpty ? 76.0 : rowCount * 60.0 + 8.0;
    final footerH = 68.0;
    final endW = math.min(screen.width - 32.0, 368.0);
    final maxH = math.max(220.0, screen.height - topSafe - 112.0);
    final endH = math.min(headerH + summaryH + listH + footerH, maxH);
    final endLeft = (screen.width - endW) / 2;
    final endTop = (center.dy - endH * 0.55)
        .clamp(topSafe + 60.0, math.max(topSafe + 60.0, screen.height - endH - 44.0))
        .toDouble();

    final startRect = Rect.fromCenter(
      center: center,
      width: 34 * k,
      height: 34 * k,
    );
    final endRect = Rect.fromLTWH(endLeft, endTop, endW, endH);
    final startR = 17 * k;
    const endR = 28.0;

    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) {
        final v = anim.value;
        final closing = anim.status == AnimationStatus.reverse;
        final t = closing ? 1 - _m3Accel.transform(1 - v) : _m3Decel.transform(v);
        final rect = Rect.lerp(startRect, endRect, t)!;
        final radius = startR + (endR - startR) * t;
        final scrimOp = (0.32 * t).clamp(0.0, 0.32);

        final chipOp = closing
            ? ((0.28 - t) / 0.28).clamp(0.0, 1.0)
            : (1.0 - t / 0.22).clamp(0.0, 1.0);
        final contentOp = closing
            ? ((t - 0.35) / 0.55).clamp(0.0, 1.0)
            : ((t - 0.25) / 0.6).clamp(0.0, 1.0);

        final isPaid = date.isBefore(today);
        final totalUsd = store.totalOf(renewals);
        final totalCny = (totalUsd * store.usdToCny).round();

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
            Positioned.fromRect(
              rect: rect,
              child: Material(
                color: Color.lerp(kInk, Colors.white, (t * 2.4).clamp(0.0, 1.0)),
                elevation: 8 * t,
                shadowColor: const Color(0x40000000),
                surfaceTintColor: Colors.transparent,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                  side: BorderSide(
                    color: Color.fromRGBO(230, 230, 236, t),
                    width: 1,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (chipOp > 0.01)
                      Opacity(
                        opacity: chipOp,
                        child: Center(
                          child: Text(
                            '${date.day}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13 * k,
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    if (contentOp > 0.01)
                      OverflowBox(
                        alignment: Alignment.topCenter,
                        minWidth: endW,
                        maxWidth: endW,
                        minHeight: endH,
                        maxHeight: endH,
                        child: Opacity(
                          opacity: contentOp,
                          child: IgnorePointer(
                            ignoring: contentOp < 0.7,
                            child: Transform.translate(
                              offset: Offset(0, 10 * (1 - contentOp)),
                              child: SizedBox(
                                width: endW,
                                height: endH,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Header
                                    SizedBox(
                                      height: headerH,
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            22, 6, 10, 0),
                                        child: Row(
                                          children: [
                                            Text(
                                              '${date.month}月${date.day}日 ${_wd[date.weekday - 1]}',
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                                color: kInk,
                                              ),
                                            ),
                                            if (renewals.isNotEmpty &&
                                                isPaid) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0x1F34C759),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: const Text(
                                                  '已扣费',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: Color(0xFF1E9E43),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            const Spacer(),
                                            IconButton(
                                              onPressed: onClose,
                                              icon: const Icon(
                                                Icons.close_rounded,
                                                size: 22,
                                                color: kGrey,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    // Summary total strip
                                    if (renewals.isNotEmpty)
                                      Container(
                                        height: summaryH,
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 20),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF5F5F8),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              '共 ${renewals.length} 项扣费',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: kGrey,
                                              ),
                                            ),
                                            const Spacer(),
                                            Text(
                                              fmtMoney(totalUsd),
                                              style: const TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                                color: kInk,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '≈ ¥$totalCny',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: kGrey,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    // Subscriptions list / empty state
                                    Expanded(
                                      child: renewals.isEmpty
                                          ? const Center(
                                              child: Text(
                                                '当天没有订阅扣费',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: kGrey,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            )
                                          : ListView.separated(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                      12, 8, 12, 4),
                                              itemCount: renewals.length,
                                              separatorBuilder: (_, _) =>
                                                  const Divider(
                                                height: 1,
                                                indent: 60,
                                                endIndent: 12,
                                                color: Color(0xFFF2F2F5),
                                              ),
                                              itemBuilder: (_, i) {
                                                final r = renewals[i];
                                                return InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  onTap: () => onEdit(r.sub),
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 10,
                                                        vertical: 10),
                                                    child: Row(
                                                      children: [
                                                        BrandIcon(
                                                          brand: r.sub.brand,
                                                          name: r.sub.name,
                                                          color: r.sub.color,
                                                          letter: r.sub.letter,
                                                          size: 36,
                                                        ),
                                                        const SizedBox(
                                                            width: 12),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                r.sub.name,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 15,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: kInk,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 2),
                                                              Text(
                                                                cycleLabel(
                                                                    r.sub.cycle),
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 12,
                                                                  color: kGrey,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        Text(
                                                          fmtIn(r.sub.amount,
                                                              r.sub.currency),
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 15,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: kInk,
                                                            fontFeatures: [
                                                              FontFeature
                                                                  .tabularFigures()
                                                            ],
                                                          ),
                                                        ),
                                                        const SizedBox(width: 2),
                                                        const Icon(
                                                          Icons
                                                              .chevron_right_rounded,
                                                          size: 18,
                                                          color: Color(
                                                              0xFFB8B8C0),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                    ),
                                    // M3 tonal action button
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          20, 4, 20, 16),
                                      child: SizedBox(
                                        height: 46,
                                        child: FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFFF2F2F6),
                                            foregroundColor: kInk,
                                            shape: const StadiumBorder(),
                                          ),
                                          onPressed: onAdd,
                                          icon: const Icon(Icons.add_rounded,
                                              size: 18),
                                          label: const Text(
                                            '在此日添加订阅',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
