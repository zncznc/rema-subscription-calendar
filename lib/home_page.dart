import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_icon.dart';
import 'buyout_page.dart';
import 'currency.dart';
import 'day_popover.dart';
import 'geometry.dart';
import 'handover_io.dart';
import 'material_day_card.dart';
import 'models.dart';
import 'month_page.dart';
import 'stage.dart';
import 'store.dart';
import 'sub_editor.dart';

const _wdShort = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});

  final AppStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final _stageKey = GlobalKey<HomeStageState>();
  late final DateTime _today = dateOnly(DateTime.now());
  late final ValueNotifier<DateTime> _viewMonth =
      ValueNotifier(DateTime(_today.year, _today.month));

  late final AnimationController _popCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 230),
  );

  DateTime? _popDate;
  Offset? _popCenter;
  bool _sortByAmount = false;
  final Set<DateTime> _expandedDays = {};

  @override
  void initState() {
    super.initState();
    _popCtrl.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) {
        setState(() {
          _popDate = null;
          _popCenter = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _popCtrl.dispose();
    _viewMonth.dispose();
    super.dispose();
  }

  void _openDay(DateTime date, Offset globalCenter) {
    final isMaterial = widget.store.motionStyle == MotionStyle.material;
    _popCtrl.duration = Duration(milliseconds: isMaterial ? 420 : 300);
    _popCtrl.reverseDuration = Duration(milliseconds: isMaterial ? 280 : 230);
    HapticFeedback.lightImpact();
    setState(() {
      _popDate = date;
      _popCenter = globalCenter;
    });
    _popCtrl.forward(from: 0);
  }

  void _closeDay() {
    if (_popDate != null) {
      _popCtrl.reverse();
    }
  }

  String _relativeDate(DateTime d) {
    final diff = daysBetween(_today, d);
    final md = '${d.month}月${d.day}日';
    if (diff == 0) return '今天 · $md';
    if (diff == 1) return '明天 · $md';
    if (diff == 2) return '后天 · $md';
    return '${_wdShort[d.weekday - 1]} · $md';
  }

  String _formatRateTime(DateTime? dt) {
    if (dt == null) return '内置估算';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return '刚刚更新';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (dt.year == _today.year &&
        dt.month == _today.month &&
        dt.day == _today.day) {
      return '$hh:$mm 更新';
    }
    return '${dt.month}/${dt.day} $hh:$mm 更新';
  }

  void _showDataSheet() {
    String? errorMsg;
    var busy = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> applyImport(String raw) async {
            final count = await widget.store.importFromJsonString(raw);
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            if (!mounted) return;
            final extra =
                count.purchases > 0 ? '、${count.purchases} 项买断' : '';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('已导入 ${count.subs} 项订阅$extra'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          Future<void> importFromFile() async {
            if (busy) return;
            setSheetState(() {
              busy = true;
              errorMsg = null;
            });
            try {
              final picked = await FilePicker.pickFile(type: FileType.any);
              if (picked == null) {
                if (ctx.mounted) setSheetState(() => busy = false);
                return;
              }
              final bytes = await picked.readAsBytes();
              final raw = utf8.decode(bytes, allowMalformed: false);
              await applyImport(raw);
            } on FormatException catch (e) {
              if (ctx.mounted) {
                setSheetState(() {
                  busy = false;
                  errorMsg = e.message;
                });
              }
            } catch (e) {
              if (ctx.mounted) {
                setSheetState(() {
                  busy = false;
                  errorMsg = '读取文件失败：$e';
                });
              }
            }
          }

          Future<void> importFromClipboard() async {
            if (busy) return;
            setSheetState(() {
              busy = true;
              errorMsg = null;
            });
            try {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final text = data?.text?.trim() ?? '';
              if (text.isEmpty) {
                if (ctx.mounted) {
                  setSheetState(() {
                    busy = false;
                    errorMsg = '剪贴板为空，请先复制 JSON 内容';
                  });
                }
                return;
              }
              await applyImport(text);
            } on FormatException catch (e) {
              if (ctx.mounted) {
                setSheetState(() {
                  busy = false;
                  errorMsg = e.message;
                });
              }
            } catch (e) {
              if (ctx.mounted) {
                setSheetState(() {
                  busy = false;
                  errorMsg = '导入失败：$e';
                });
              }
            }
          }

          Future<void> copyBackup() async {
            final jsonText = exportHandoverJson(widget.store);
            await Clipboard.setData(ClipboardData(text: jsonText));
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('已复制备份 JSON 到剪贴板'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          Future<void> confirmClearAll() async {
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (dCtx) => AlertDialog(
                backgroundColor: Colors.white,
                title: const Text('清空全部数据'),
                content: const Text('确定清空所有订阅和买断记录吗？建议先复制备份 JSON。'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx, false),
                    child: const Text('取消', style: TextStyle(color: kGrey)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx, true),
                    child: const Text('清空',
                        style: TextStyle(color: Color(0xFFD93025))),
                  ),
                ],
              ),
            );
            if (ok != true) return;
            await widget.store.clearAllData();
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('已清空全部订阅与买断记录'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20, 14, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0E0E5),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '一键导入 / 备份数据',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '支持直接导入 subscription-calendar-handover.json（将替换当前列表）',
                      style: TextStyle(fontSize: 12.5, color: kGrey),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F0),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          errorMsg!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFFD93025),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kInk,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: busy ? null : importFromFile,
                      icon: const Icon(Icons.file_open_outlined, size: 18),
                      label: const Text(
                        '从文件一键导入 (.json)',
                        style: TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: busy ? null : importFromClipboard,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
                          child: Row(
                            children: [
                              Icon(Icons.content_paste_rounded,
                                  size: 18, color: kInk),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '从剪贴板一键导入 JSON',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: kInk,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18, color: kGrey),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: busy ? null : copyBackup,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
                          child: Row(
                            children: [
                              Icon(Icons.copy_all_rounded,
                                  size: 18, color: kInk),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '复制备份 JSON 到剪贴板',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: kInk,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18, color: kGrey),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: busy ? null : confirmClearAll,
                        child: const Text(
                          '清空全部订阅与买断',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFFD93025),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showRateSheet() {
    final ctrl = TextEditingController(
        text: widget.store.usdToCny.toStringAsFixed(2));
    final vm = _viewMonth.value;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ListenableBuilder(
        listenable: widget.store,
        builder: (_, _) {
          final store = widget.store;
          final monthTotal = store.monthTotalUsd(vm.year, vm.month);
          final summary = store.summary(vm.year, vm.month, _today);
          final monthlyRunRate = store.subs.fold<double>(0, (sum, s) {
            final u = store.usd(s.amount, s.currency);
            return sum +
                switch (s.cycle) {
                  Cycle.weekly => u * 52 / 12,
                  Cycle.monthly => u,
                  Cycle.quarterly => u / 3,
                  Cycle.yearly => u / 12,
                };
          });
          final style = store.motionStyle;

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20, 14, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0E0E5),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${vm.month}月费用估算',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _StatRow(
                      label: summaryLabel(vm.month, summary.kind),
                      value:
                          '${fmtMoney(summary.usd)} (≈ ¥${(summary.usd * store.usdToCny).round()})',
                    ),
                    const SizedBox(height: 8),
                    _StatRow(
                      label: '${vm.month}月合计',
                      value:
                          '${fmtMoney(monthTotal)} (≈ ¥${(monthTotal * store.usdToCny).round()})',
                    ),
                    const SizedBox(height: 8),
                    _StatRow(
                      label: '年化折算',
                      value:
                          '${fmtMoney(monthlyRunRate * 12)} (≈ ¥${(monthlyRunRate * 12 * store.usdToCny).round()})',
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F7FA),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Text(
                                '实时汇率（兑 CNY）',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: kInk,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${store.ratesSource} · ${_formatRateTime(store.ratesUpdatedAt)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: kGrey,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: store.isRefreshingRates
                                      ? null
                                      : () async {
                                          final ok =
                                              await store.refreshLiveRates();
                                          if (ok && ctx.mounted) {
                                            ctrl.text = store.usdToCny
                                                .toStringAsFixed(2);
                                          }
                                        },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    child: store.isRefreshingRates
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: kInk,
                                            ),
                                          )
                                        : const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.refresh_rounded,
                                                  size: 14, color: kInk),
                                              SizedBox(width: 3),
                                              Text(
                                                '刷新',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: kInk,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final code in const [
                                'USD',
                                'HKD',
                                'EUR',
                                'GBP',
                                'JPY'
                              ])
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$code ¥${(store.rates[code] ?? 0).toStringAsFixed(code == 'JPY' ? 3 : 2)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF3A3A3E),
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (store.ratesError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              store.ratesError!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFFD93025),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '动效风格',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kGrey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F5F7),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          for (final item in const [
                            (MotionStyle.material, 'Material 3 原生'),
                            (MotionStyle.rema, 'Rema 卷轴'),
                          ])
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  store.setMotionStyle(item.$1);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: const Cubic(0.05, 0.7, 0.1, 1.0),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 9),
                                  decoration: BoxDecoration(
                                    color: style == item.$1
                                        ? Colors.white
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: style == item.$1
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x14000000),
                                              blurRadius: 4,
                                              offset: Offset(0, 1),
                                            )
                                          ]
                                        : null,
                                  ),
                                  child: Center(
                                    child: Text(
                                      item.$2,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: style == item.$1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: style == item.$1 ? kInk : kGrey,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '手动覆盖 USD 汇率（1 USD = ? CNY）',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kGrey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ctrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: kInk),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFFF5F5F7),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: kInk,
                            foregroundColor: Colors.white,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                          ),
                          onPressed: () {
                            final v = double.tryParse(ctrl.text.trim());
                            if (v != null && v > 0) {
                              store.setRate(v);
                            }
                            Navigator.pop(ctx);
                          },
                          child: const Text('应用'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Material(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.pop(ctx);
                          _showDataSheet();
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Icon(Icons.import_export_rounded,
                                  size: 18, color: kInk),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '数据导入 / 备份',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: kInk,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18, color: kGrey),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final topSafe = MediaQuery.paddingOf(context).top;
    final k = ((screen.width - 28) / 270).clamp(0.9, 1.55);
    final geo = Geo(k);
    final hPad = math.max(14.0, (screen.width - geo.w) / 2);

    return PopScope(
      canPop: _popDate == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _popDate != null) _closeDay();
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final upcoming = widget.store.upcoming(_today, 45);
          if (_sortByAmount) {
            upcoming.sort((a, b) => widget.store
                .totalOf(b.value)
                .compareTo(widget.store.totalOf(a.value)));
          }
          final allSubs = [...widget.store.subs]
            ..sort((a, b) => a.start.day.compareTo(b.start.day));

          return Stack(
            children: [
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    // Fixed top bar
                    ValueListenableBuilder<DateTime>(
                      valueListenable: _viewMonth,
                      builder: (_, vm, _) {
                        final summary =
                            widget.store.summary(vm.year, vm.month, _today);
                        final rmb =
                            (summary.usd * widget.store.usdToCny).round();
                        return SizedBox(
                          height: 52,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: hPad),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const IgnorePointer(
                                  child: Text(
                                    '订阅',
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      color: kInk,
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    Material(
                                      color: const Color(0xFFF5F5F7),
                                      borderRadius: BorderRadius.circular(18),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: _showRateSheet,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          child: Text(
                                            '≈ ¥$rmb',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: kInk,
                                              fontFeatures: [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Material(
                                      color: const Color(0xFFF5F5F7),
                                      borderRadius: BorderRadius.circular(18),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                BuyoutPage(store: widget.store),
                                          ),
                                        ),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.inventory_2_outlined,
                                                  size: 13.5, color: kInk),
                                              SizedBox(width: 4),
                                              Text(
                                                '买断',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: kInk,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Material(
                                      color: kInk,
                                      shape: const CircleBorder(),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () => showSubEditor(
                                            context, widget.store,
                                            initialDate: _today),
                                        child: const SizedBox(
                                          width: 30,
                                          height: 30,
                                          child: Icon(Icons.add_rounded,
                                              size: 18, color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    // Scrollable stage + upcoming renewals
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics()),
                        padding: const EdgeInsets.only(bottom: 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            HomeStage(
                              key: _stageKey,
                              store: widget.store,
                              geo: geo,
                              today: _today,
                              viewMonth: _viewMonth,
                              screenW: screen.width,
                              onDayTap: _openDay,
                            ),
                            const SizedBox(height: 24),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: hPad),
                              child: Row(
                                children: [
                                  const Text(
                                    '即将续费',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: kInk,
                                    ),
                                  ),
                                  const Spacer(),
                                  Material(
                                    color: const Color(0xFFF5F5F7),
                                    borderRadius: BorderRadius.circular(14),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => setState(() =>
                                          _sortByAmount = !_sortByAmount),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              _sortByAmount ? '按金额' : '按日期',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF55555B),
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            const Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                size: 16,
                                                color: Color(0xFF55555B)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (upcoming.isEmpty)
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: hPad, vertical: 18),
                                child: const Text(
                                  '未来 45 天内暂无续费',
                                  style:
                                      TextStyle(color: kGrey, fontSize: 13.5),
                                ),
                              )
                            else
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: hPad),
                                child: Column(
                                  children: [
                                    for (final entry in upcoming)
                                      _UpcomingGroupTile(
                                        date: entry.key,
                                        renewals: entry.value,
                                        subtitle: _relativeDate(entry.key),
                                        store: widget.store,
                                        expanded:
                                            _expandedDays.contains(entry.key),
                                        onToggleExpand: () => setState(() {
                                          if (!_expandedDays
                                              .remove(entry.key)) {
                                            _expandedDays.add(entry.key);
                                          }
                                        }),
                                        onEdit: (s) => showSubEditor(
                                            context, widget.store,
                                            existing: s),
                                      ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 24),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: hPad),
                              child: Row(
                                children: [
                                  Text(
                                    '全部订阅 (${allSubs.length})',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: kInk,
                                    ),
                                  ),
                                  const Spacer(),
                                  Material(
                                    color: const Color(0xFFF5F5F7),
                                    borderRadius: BorderRadius.circular(14),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: _showDataSheet,
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        child: Text(
                                          '导入 / 备份',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF55555B),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                    onTap: () => showSubEditor(
                                        context, widget.store,
                                        initialDate: _today),
                                    child: const Text(
                                      '+ 添加',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: kInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: hPad),
                              child: Column(
                                children: [
                                  for (final s in allSubs)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => showSubEditor(
                                          context, widget.store,
                                          existing: s),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10),
                                        child: Row(
                                          children: [
                                            BrandIcon(
                                              brand: s.brand,
                                              name: s.name,
                                              color: s.color,
                                              letter: s.letter,
                                              size: 32,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    s.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: kInk,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${cycleLabel(s.cycle)} · ${s.start.month}月${s.start.day}日${s.note.isEmpty ? '' : ' · ${s.note}'}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: kGrey,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              fmtIn(s.amount, s.currency),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: kInk,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_popDate != null && _popCenter != null)
                widget.store.motionStyle == MotionStyle.material
                    ? MaterialDayCard(
                        anim: _popCtrl,
                        geo: geo,
                        date: _popDate!,
                        today: _today,
                        renewals: widget.store.renewalsOn(_popDate!),
                        center: _popCenter!,
                        screen: screen,
                        topSafe: topSafe,
                        store: widget.store,
                        onClose: _closeDay,
                        onEdit: (s) {
                          _closeDay();
                          showSubEditor(context, widget.store, existing: s);
                        },
                        onAdd: () {
                          final d = _popDate!;
                          _closeDay();
                          showSubEditor(context, widget.store, initialDate: d);
                        },
                      )
                    : DayPopover(
                        anim: _popCtrl,
                        geo: geo,
                        date: _popDate!,
                        today: _today,
                        renewals: widget.store.renewalsOn(_popDate!),
                        center: _popCenter!,
                        screen: screen,
                        topSafe: topSafe,
                        store: widget.store,
                        onClose: _closeDay,
                        onEdit: (s) {
                          _closeDay();
                          showSubEditor(context, widget.store, existing: s);
                        },
                        onAdd: () {
                          final d = _popDate!;
                          _closeDay();
                          showSubEditor(context, widget.store, initialDate: d);
                        },
                      ),
            ],
          );
        },
      ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: kGrey)),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: kInk,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _UpcomingGroupTile extends StatelessWidget {
  const _UpcomingGroupTile({
    required this.date,
    required this.renewals,
    required this.subtitle,
    required this.store,
    required this.expanded,
    required this.onToggleExpand,
    required this.onEdit,
  });

  final DateTime date;
  final List<Renewal> renewals;
  final String subtitle;
  final AppStore store;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final void Function(Subscription) onEdit;

  @override
  Widget build(BuildContext context) {
    if (renewals.length == 1) {
      final sub = renewals.first.sub;
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onEdit(sub),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              BrandIcon(
                brand: sub.brand,
                name: sub.name,
                color: sub.color,
                letter: sub.letter,
                size: 38,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sub.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: kGrey),
                    ),
                  ],
                ),
              ),
              Text(
                fmtIn(sub.amount, sub.currency),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: kInk,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final shown = renewals.take(3).toList();
    final names = renewals.map((r) => r.sub.name).join('、');
    final total = store.totalOf(renewals);

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onToggleExpand,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = shown.length - 1; i >= 0; i--)
                        Positioned(
                          left: i * 5.5,
                          bottom: i * 5.0,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: const Color(0xE6FFFFFF),
                                width: 1.0,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x28000000),
                                  blurRadius: 3,
                                  offset: Offset(0, 1),
                                )
                              ],
                            ),
                            child: BrandIcon(
                              brand: shown[i].sub.brand,
                              name: shown[i].sub.name,
                              color: shown[i].sub.color,
                              letter: shown[i].sub.letter,
                              size: 25,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${renewals.length} 项订阅',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$subtitle · $names',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: kGrey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  fmtMoney(total),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 2),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: kGrey),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: const Cubic(0.05, 0.7, 0.1, 1.0),
          alignment: Alignment.topCenter,
          child: expanded
              ? Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F8FA),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      for (final r in renewals)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => onEdit(r.sub),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Row(
                              children: [
                                BrandIcon(
                                  brand: r.sub.brand,
                                  name: r.sub.name,
                                  color: r.sub.color,
                                  letter: r.sub.letter,
                                  size: 28,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    r.sub.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: kInk,
                                    ),
                                  ),
                                ),
                                Text(
                                  fmtIn(r.sub.amount, r.sub.currency),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF3A3A3E),
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
