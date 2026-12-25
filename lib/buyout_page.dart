import 'package:material_ui/material_ui.dart';

import 'brand_icon.dart';
import 'currency.dart';
import 'models.dart';
import 'month_page.dart';
import 'store.dart';

class BuyoutPage extends StatelessWidget {
  const BuyoutPage({super.key, required this.store});

  final AppStore store;

  Future<void> _openEditor(BuildContext context, {Purchase? existing}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _PurchaseEditorSheet(store: store, existing: existing),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = [...store.purchases]
          ..sort((a, b) => b.date.compareTo(a.date));
        final totalUsd = store.purchasesTotalUsd;
        final totalCny = (totalUsd * store.usdToCny).round();

        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 52,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.chevron_left_rounded,
                              size: 28, color: kInk),
                        ),
                        const Expanded(
                          child: Center(
                            child: Text(
                              '买断软件',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: kInk,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _openEditor(context),
                          icon: const Icon(Icons.add_rounded,
                              size: 24, color: kInk),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                  child: Column(
                    children: [
                      Text(
                        fmtMoney(totalUsd),
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          color: kInk,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '共 ${items.length} 款买断软件 · 约 ¥$totalCny',
                        style: const TextStyle(
                          fontSize: 13,
                          color: kGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFF0F0F4)),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.inventory_2_outlined,
                                  size: 40, color: Color(0xFFC8C8CE)),
                              const SizedBox(height: 12),
                              const Text(
                                '还没有记录买断软件',
                                style: TextStyle(color: kGrey, fontSize: 14),
                              ),
                              const SizedBox(height: 14),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: kInk,
                                  foregroundColor: Colors.white,
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () => _openEditor(context),
                                child: const Text('+ 添加买断软件'),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Divider(
                              height: 1, color: Color(0xFFF2F2F5)),
                          itemBuilder: (ctx, i) {
                            final p = items[i];
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _openEditor(ctx, existing: p),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Row(
                                  children: [
                                    BrandIcon(
                                      brand: p.brand,
                                      name: p.name,
                                      color: p.color,
                                      size: 38,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: kInk,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            p.note.isEmpty
                                                ? '${p.date.year}年${p.date.month}月${p.date.day}日 买断'
                                                : '${p.date.year}年${p.date.month}月${p.date.day}日 · ${p.note}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: kGrey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      fmtIn(p.price, p.currency),
                                      style: const TextStyle(
                                        fontSize: 15,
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
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PurchaseEditorSheet extends StatefulWidget {
  const _PurchaseEditorSheet({required this.store, this.existing});

  final AppStore store;
  final Purchase? existing;

  @override
  State<_PurchaseEditorSheet> createState() => _PurchaseEditorSheetState();
}

class _PurchaseEditorSheetState extends State<_PurchaseEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _note;
  late String _brand;
  late int _color;
  late String _currency;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _brand = e?.brand ?? 'custom';
    _color = e?.color ?? customColors.first;
    _currency = e?.currency ?? 'USD';
    _date = dateOnly(e?.date ?? DateTime.now());
    _name = TextEditingController(text: e?.name ?? '');
    _price = TextEditingController(
      text: e == null
          ? ''
          : (e.currency == 'JPY'
              ? e.price.round().toString()
              : e.price.toStringAsFixed(2)),
    );
    _note = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFB5B5BC), fontSize: 14),
        filled: true,
        fillColor: const Color(0xFFF5F5F7),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  Future<void> _pickDate() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (p != null && mounted) setState(() => _date = dateOnly(p));
  }

  void _save() {
    final name = _name.text.trim();
    final price = double.tryParse(_price.text.trim().replaceAll(',', ''));
    if (name.isEmpty) {
      setState(() => _error = '请输入软件名称');
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _error = '请输入有效的金额');
      return;
    }
    widget.store.upsertPurchase(Purchase(
      id: widget.existing?.id ?? widget.store.newId(),
      name: name,
      brand: _brand,
      color: _color,
      price: price,
      currency: _currency,
      date: _date,
      note: _note.text.trim(),
    ));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existing != null;
    return Container(
      margin: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 36),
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
                    isEdit ? '编辑买断软件' : '添加买断软件',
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
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in customColors)
                    GestureDetector(
                      onTap: () => setState(() {
                        _brand = 'custom';
                        _color = c;
                      }),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: _brand == 'custom' && c == _color
                              ? Border.all(color: kInk, width: 2.5)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                style: const TextStyle(fontSize: 15, color: kInk),
                decoration: _dec('软件名称，如 CleanShot X'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _price,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: kInk,
                      ),
                      decoration: _dec('0.00').copyWith(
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
                            color: kInk),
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
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _pickDate,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F5F7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded,
                          size: 16, color: kInk),
                      const SizedBox(width: 8),
                      Text(
                        '${_date.year}年${_date.month}月${_date.day}日',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: kInk),
                      ),
                      const Spacer(),
                      const Icon(Icons.chevron_right_rounded,
                          size: 18, color: kGrey),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                style: const TextStyle(fontSize: 14, color: kInk),
                decoration: _dec('备注（可选）'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: const TextStyle(
                        color: Color(0xFFFF3B30), fontSize: 13)),
              ],
              const SizedBox(height: 18),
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
                    isEdit ? '保存修改' : '添加记录',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              if (isEdit) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    widget.store.deletePurchase(widget.existing!.id);
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    '删除记录',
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
