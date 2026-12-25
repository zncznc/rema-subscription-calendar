import 'package:material_ui/material_ui.dart';

import 'brand_icon.dart';
import 'currency.dart';
import 'models.dart';
import 'month_page.dart';
import 'store.dart';

Future<void> showSubEditor(
  BuildContext context,
  AppStore store, {
  Subscription? existing,
  DateTime? initialDate,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SubEditorSheet(
        store: store,
        existing: existing,
        initialDate: initialDate,
      ),
    );

class _SubEditorSheet extends StatefulWidget {
  const _SubEditorSheet({
    required this.store,
    this.existing,
    this.initialDate,
  });

  final AppStore store;
  final Subscription? existing;
  final DateTime? initialDate;

  @override
  State<_SubEditorSheet> createState() => _SubEditorSheetState();
}

class _SubEditorSheetState extends State<_SubEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late String _brand;
  late int _color;
  late String _currency;
  late Cycle _cycle;
  late DateTime _start;
  DateTime? _startsOn;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _brand = e?.brand ?? 'spotify';
    _color = e?.color ?? customColors.first;
    _currency = e?.currency ?? 'USD';
    _cycle = e?.cycle ?? Cycle.monthly;
    _start = dateOnly(e?.start ?? widget.initialDate ?? DateTime.now());
    _startsOn = e?.startsOn == null ? null : dateOnly(e!.startsOn!);
    _name = TextEditingController(text: e?.name ?? '');
    _amount = TextEditingController(
      text: e == null
          ? ''
          : (e.currency == 'JPY'
              ? e.amount.round().toString()
              : e.amount.toStringAsFixed(2)),
    );
    _note = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _pickBrand(BrandInfo b) {
    final prevLabel = brands
        .firstWhere((e) => e.key == _brand, orElse: () => brands.last)
        .label;
    setState(() {
      _brand = b.key;
      if (b.key != 'custom' &&
          (_name.text.trim().isEmpty || _name.text.trim() == prevLabel)) {
        _name.text = b.label;
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _start = dateOnly(picked));
    }
  }

  Future<void> _pickStartsOn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startsOn ?? _start,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _startsOn = dateOnly(picked));
    }
  }

  void _save() {
    final name = _name.text.trim();
    final amt = double.tryParse(_amount.text.trim().replaceAll(',', ''));
    if (name.isEmpty) {
      setState(() => _error = '请输入订阅名称');
      return;
    }
    if (amt == null || amt < 0) {
      setState(() => _error = '请输入有效的金额');
      return;
    }
    final sub = Subscription(
      id: widget.existing?.id ?? widget.store.newId(),
      name: name,
      brand: _brand,
      color: _color,
      amount: amt,
      currency: _currency,
      cycle: _cycle,
      start: _start,
      startsOn: _startsOn,
      letter: widget.existing?.letter ?? '',
      note: _note.text.trim(),
    );
    widget.store.upsertSub(sub);
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final id = widget.existing?.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('删除订阅',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: kInk)),
        content: Text('确定删除「${widget.existing!.name}」吗？',
            style: const TextStyle(color: Color(0xFF3A3A3E))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(color: kGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Color(0xFFFF3B30))),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      widget.store.deleteSub(id);
      Navigator.of(context).pop();
    }
  }

  InputDecoration _fieldDec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFB5B5BC), fontSize: 14),
        filled: true,
        fillColor: const Color(0xFFF5F5F7),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existing != null;
    return Container(
      margin: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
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
              Row(
                children: [
                  Text(
                    isEdit ? '编辑订阅' : '添加订阅',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: kInk,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: kGrey),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('品牌图标',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 8),
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: brands.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final b = brands[i];
                    final sel = b.key == _brand;
                    return GestureDetector(
                      onTap: () => _pickBrand(b),
                      child: Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: sel ? kInk : const Color(0xFFECECF0),
                            width: sel ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: BrandIcon(
                            brand: b.key,
                            name: b.key == 'custom'
                                ? (_name.text.trim().isEmpty ? '?' : _name.text)
                                : b.label,
                            color: _color,
                            size: 32,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_brand == 'custom') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final c in customColors)
                      GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: c == _color
                                ? Border.all(color: kInk, width: 2.5)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              const Text('名称',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 6),
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                style: const TextStyle(fontSize: 15, color: kInk),
                decoration: _fieldDec('例如 Spotify、iCloud+'),
                onChanged: (_) {
                  if (_brand == 'custom') setState(() {});
                },
              ),
              const SizedBox(height: 14),
              const Text('金额与币种',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _amount,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: kInk,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: _fieldDec('0.00').copyWith(
                        prefixText: '${currencySymbol(_currency)} ',
                        prefixStyle: const TextStyle(
                            color: kInk,
                            fontSize: 15,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _currency,
                        dropdownColor: Colors.white,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                        items: [
                          for (final c in currencies)
                            DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _currency = v);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('扣费周期',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    for (final c in Cycle.values)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _cycle = c),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: c == _cycle ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                              boxShadow: c == _cycle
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
                                cycleLabel(c),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: c == _cycle
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: c == _cycle ? kInk : kGrey,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('开始 / 扣费日期',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: _pickDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F5F7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, size: 16, color: kInk),
                      const SizedBox(width: 8),
                      Text(
                        '${_start.year}年${_start.month}月${_start.day}日',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.chevron_right_rounded, size: 18, color: kGrey),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text('生效起始日（选填，此日前不计入待付）',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: _pickStartsOn,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F5F7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_rounded, size: 16, color: kInk),
                      const SizedBox(width: 8),
                      Text(
                        _startsOn == null
                            ? '已生效（无限制）'
                            : '${_startsOn!.year}年${_startsOn!.month}月${_startsOn!.day}日',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _startsOn == null ? kGrey : kInk,
                        ),
                      ),
                      const Spacer(),
                      if (_startsOn != null)
                        GestureDetector(
                          onTap: () => setState(() => _startsOn = null),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(Icons.close_rounded, size: 18, color: kGrey),
                          ),
                        )
                      else
                        const Icon(Icons.chevron_right_rounded, size: 18, color: kGrey),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text('备注（可选）',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGrey)),
              const SizedBox(height: 6),
              TextField(
                controller: _note,
                style: const TextStyle(fontSize: 14, color: kInk),
                decoration: _fieldDec('例如 家庭组共享、Apple ID 扣款'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFFF3B30), fontSize: 13),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kInk,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _save,
                  child: Text(
                    isEdit ? '保存修改' : '保存订阅',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              if (isEdit) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _delete,
                  child: const Text(
                    '删除此订阅',
                    style: TextStyle(
                      color: Color(0xFFFF3B30),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
