import 'dart:convert';

import 'models.dart';
import 'store.dart';

class HandoverImportResult {
  const HandoverImportResult({
    required this.subs,
    required this.purchases,
    required this.rates,
  });

  final List<Subscription> subs;
  final List<Purchase> purchases;
  final Map<String, double> rates;
}

String _fmtIsoDate(DateTime d) {
  final dd = dateOnly(d);
  final y = dd.year.toString().padLeft(4, '0');
  final m = dd.month.toString().padLeft(2, '0');
  final day = dd.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

int _parseColor(dynamic raw, {int fallback = 0xFF5B5BD6}) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) {
    var s = raw.trim();
    if (s.startsWith('#')) s = s.substring(1);
    if (s.startsWith('0x') || s.startsWith('0X')) s = s.substring(2);
    if (s.length == 6) s = 'FF$s';
    if (s.length == 8) {
      final parsed = int.tryParse(s, radix: 16);
      if (parsed != null) return parsed;
    }
  }
  return fallback;
}

String _formatColorHex(int color) =>
    '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

Cycle _parseCycle(Map<String, dynamic> item) {
  final rawCycle = item['cycle'];
  if (rawCycle is String && rawCycle.trim().isNotEmpty) {
    final name = rawCycle.trim().toLowerCase();
    for (final c in Cycle.values) {
      if (c.name == name) return c;
    }
  }
  final cm = item['cycleMonths'];
  if (cm is num) {
    return switch (cm.toInt()) {
      1 => Cycle.monthly,
      3 => Cycle.quarterly,
      12 => Cycle.yearly,
      _ => Cycle.monthly,
    };
  }
  return Cycle.monthly;
}

DateTime? _parseOptionalDate(dynamic raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  final dt = DateTime.tryParse(s);
  return dt == null ? null : dateOnly(dt);
}

/// Parses both the handover JSON schema (`subscription-calendar-handover.json`)
/// and this app's exported JSON format.
HandoverImportResult parseHandoverJson(String raw) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('\uFEFF')) {
    cleaned = cleaned.substring(1).trim();
  }
  if (cleaned.isEmpty) {
    throw const FormatException('JSON 内容为空');
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(cleaned);
  } catch (_) {
    throw const FormatException('JSON 格式无效，请检查内容是否完整');
  }
  if (decoded is! Map) {
    throw const FormatException('JSON 格式无效，请检查内容是否完整');
  }
  final map = Map<String, dynamic>.from(decoded);

  final rates = <String, double>{};
  final rawRates = map['rates'];
  if (rawRates is Map) {
    for (final e in rawRates.entries) {
      final code = e.key.toString().trim().toUpperCase();
      final val = e.value;
      if (code.isNotEmpty && val is num && val.toDouble() > 0) {
        rates[code] = val.toDouble();
      }
    }
  }

  final rawSubs = map['subscriptions'] ?? map['subs'];
  if (rawSubs is! List) {
    throw const FormatException('未找到 subscriptions 列表字段');
  }

  final subs = <Subscription>[];
  for (var i = 0; i < rawSubs.length; i++) {
    final entry = rawSubs[i];
    if (entry is! Map) {
      throw FormatException('第 ${i + 1} 条订阅不是有效对象');
    }
    final item = Map<String, dynamic>.from(entry);
    final name = (item['name']?.toString() ?? '').trim();
    if (name.isEmpty) {
      throw FormatException('第 ${i + 1} 条订阅缺少 name');
    }

    final rawAmt = item['amount'];
    if (rawAmt is! num || rawAmt.toDouble() < 0) {
      throw FormatException('第 ${i + 1} 条订阅金额无效');
    }
    final amount = rawAmt.toDouble();

    final currency = (item['currency']?.toString() ?? 'USD').trim().toUpperCase();
    final cycle = _parseCycle(item);

    final rawStart = item['anchorDate'] ?? item['start'];
    if (rawStart == null || rawStart.toString().trim().isEmpty) {
      throw FormatException('第 ${i + 1} 条订阅缺少 anchorDate / start 日期');
    }
    final startParsed = DateTime.tryParse(rawStart.toString().trim());
    if (startParsed == null) {
      throw FormatException('第 ${i + 1} 条订阅日期格式无效：$rawStart');
    }

    final rawStartsOn = item['startsOn'];
    DateTime? startsOn;
    if (rawStartsOn != null && rawStartsOn.toString().trim().isNotEmpty) {
      startsOn = _parseOptionalDate(rawStartsOn);
      if (startsOn == null) {
        throw FormatException('第 ${i + 1} 条订阅 startsOn 格式无效：$rawStartsOn');
      }
    }

    final rawId = item['id']?.toString().trim() ?? '';
    final id = rawId.isNotEmpty
        ? rawId
        : 'imp-${i + 1}-${name.hashCode.toUnsigned(32)}';

    subs.add(
      Subscription(
        id: id,
        name: name,
        brand: (item['brand']?.toString() ?? 'custom').trim().isEmpty
            ? 'custom'
            : item['brand'].toString().trim(),
        color: _parseColor(item['color']),
        amount: amount,
        currency: currency.isEmpty ? 'USD' : currency,
        cycle: cycle,
        start: dateOnly(startParsed),
        startsOn: startsOn,
        letter: (item['letter']?.toString() ?? '').trim(),
        note: (item['note']?.toString() ?? '').trim(),
      ),
    );
  }

  final purchases = <Purchase>[];
  final rawPurchases = map['lifetime'] ?? map['purchases'];
  if (rawPurchases is List) {
    for (var i = 0; i < rawPurchases.length; i++) {
      final entry = rawPurchases[i];
      if (entry is! Map) continue;
      final item = Map<String, dynamic>.from(entry);
      final name = (item['name']?.toString() ?? '').trim();
      if (name.isEmpty) continue;
      final rawPrice = item['price'] ?? item['amount'] ?? 0;
      final price = rawPrice is num ? rawPrice.toDouble() : 0.0;
      final currency =
          (item['currency']?.toString() ?? 'USD').trim().toUpperCase();
      final dt = _parseOptionalDate(item['date'] ?? item['purchaseDate']) ??
          dateOnly(DateTime.now());
      final rawId = item['id']?.toString().trim() ?? '';
      purchases.add(
        Purchase(
          id: rawId.isNotEmpty
              ? rawId
              : 'buy-${i + 1}-${name.hashCode.toUnsigned(32)}',
          name: name,
          brand: (item['brand']?.toString() ?? 'custom').trim().isEmpty
              ? 'custom'
              : item['brand'].toString().trim(),
          color: _parseColor(item['color']),
          price: price < 0 ? 0 : price,
          currency: currency.isEmpty ? 'USD' : currency,
          date: dt,
          note: (item['note']?.toString() ?? '').trim(),
        ),
      );
    }
  }

  return HandoverImportResult(
    subs: subs,
    purchases: purchases,
    rates: rates,
  );
}

/// Serializes the current store into a pretty JSON compatible with
/// `subscription-calendar-handover.json`.
String exportHandoverJson(AppStore store) {
  final rateEntries = store.rates.entries
      .where((e) => e.key.toUpperCase() != 'CNY')
      .toList()
    ..sort((a, b) => a.key.compareTo(b.key));

  final payload = <String, dynamic>{
    'fieldNotes':
        'anchorDate=最近一次/下一次扣费日，按 cycle/cycleMonths 推算后续；startsOn=生效起始日（此前不计入待付），null=已生效；amount=每期金额；rates=兑人民币估算汇率',
    'rates': {for (final e in rateEntries) e.key: e.value},
    'subscriptions': [
      for (final s in store.subs)
        <String, dynamic>{
          'id': s.id,
          'name': s.name,
          'brand': s.brand,
          'amount': s.amount,
          'currency': s.currency,
          'cycle': s.cycle.name,
          if (s.cycle != Cycle.weekly)
            'cycleMonths': switch (s.cycle) {
              Cycle.monthly => 1,
              Cycle.quarterly => 3,
              Cycle.yearly => 12,
              Cycle.weekly => 1,
            },
          'anchorDate': _fmtIsoDate(s.start),
          'startsOn': s.startsOn == null ? null : _fmtIsoDate(s.startsOn!),
          'color': _formatColorHex(s.color),
          'letter': s.letter,
          'note': s.note,
        },
    ],
    'lifetime': [
      for (final p in store.purchases)
        <String, dynamic>{
          'id': p.id,
          'name': p.name,
          'brand': p.brand,
          'color': _formatColorHex(p.color),
          'price': p.price,
          'currency': p.currency,
          'date': _fmtIsoDate(p.date),
          'note': p.note,
        },
    ],
  };

  return const JsonEncoder.withIndent('  ').convert(payload);
}
