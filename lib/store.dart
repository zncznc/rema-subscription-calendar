import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'currency.dart';
import 'handover_io.dart';
import 'models.dart';
import 'rate_service.dart';

enum SummaryKind { remaining, due, paid }

enum MotionStyle { material, rema }

class MonthSummary {
  const MonthSummary(this.usd, this.kind);
  final double usd;
  final SummaryKind kind;
}

/// Local persisted state: subscriptions, one-off purchases, rates and settings.
class AppStore extends ChangeNotifier {
  List<Subscription> subs = [];
  List<Purchase> purchases = [];
  Map<String, double> rates = Map<String, double>.from(defaultRatesToCny);
  DateTime? ratesUpdatedAt;
  String ratesSource = '内置估算';
  bool isRefreshingRates = false;
  String? ratesError;
  MotionStyle motionStyle = MotionStyle.rema;
  late SharedPreferences _prefs;

  double get usdToCny => rates['USD'] ?? defaultRatesToCny['USD']!;

  bool get shouldAutoRefreshRates =>
      ratesUpdatedAt == null ||
      DateTime.now().difference(ratesUpdatedAt!).inHours >= 6;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final rJson = _prefs.getString('rates_v1');
    if (rJson != null) {
      final decoded = jsonDecode(rJson) as Map<String, dynamic>;
      rates = {
        ...defaultRatesToCny,
        for (final e in decoded.entries) e.key: (e.value as num).toDouble(),
      };
    } else {
      rates = Map<String, double>.from(defaultRatesToCny);
      final legacyUsd = _prefs.getDouble('usdToCny');
      if (legacyUsd != null && legacyUsd > 0) {
        rates['USD'] = legacyUsd;
      }
    }
    final updatedRaw = _prefs.getString('ratesUpdatedAt_v1');
    if (updatedRaw != null) {
      ratesUpdatedAt = DateTime.tryParse(updatedRaw);
    }
    ratesSource = _prefs.getString('ratesSource_v1') ?? '内置估算';

    final ms = _prefs.getString('motionStyle_v2');
    motionStyle = MotionStyle.values.firstWhere(
      (e) => e.name == ms,
      orElse: () => MotionStyle.rema,
    );

    final s = _prefs.getString('subs_v1');
    final p = _prefs.getString('purchases_v1');
    if (s != null) {
      subs = (jsonDecode(s) as List)
          .map((e) => Subscription.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (p != null) {
      purchases = (jsonDecode(p) as List)
          .map((e) => Purchase.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    // Seed generic demo subscriptions once on a fresh install.
    if (!(_prefs.getBool('seeded_demo_v1') ?? false)) {
      if (subs.isEmpty) {
        _seedDemo();
      }
      await _prefs.setBool('seeded_demo_v1', true);
      await _prefs.setBool('seeded', true);
      await _save();
    }
  }

  void _seedDemo() {
    final now = dateOnly(DateTime.now());
    final y = now.year;
    final m = now.month;
    purchases = [];
    subs = [
      Subscription(
        id: 'demo-notion',
        name: 'Notion',
        brand: 'notion',
        color: 0xFF111114,
        amount: 12.0,
        currency: 'USD',
        cycle: Cycle.monthly,
        start: DateTime(y, m, 5),
      ),
      Subscription(
        id: 'demo-spotify',
        name: 'Spotify',
        brand: 'spotify',
        color: 0xFF1DB954,
        amount: 12.99,
        currency: 'USD',
        cycle: Cycle.monthly,
        start: DateTime(y, m, 12),
      ),
      Subscription(
        id: 'demo-figma',
        name: 'Figma',
        brand: 'figma',
        color: 0xFF111114,
        amount: 16.0,
        currency: 'USD',
        cycle: Cycle.monthly,
        start: DateTime(y, m, 12),
      ),
      Subscription(
        id: 'demo-netflix',
        name: 'Netflix',
        brand: 'netflix',
        color: 0xFFE50914,
        amount: 17.99,
        currency: 'USD',
        cycle: Cycle.monthly,
        start: DateTime(y, m, 12),
      ),
      Subscription(
        id: 'demo-icloud',
        name: 'iCloud+',
        brand: 'icloud',
        color: 0xFF3B82F6,
        amount: 9.99,
        currency: 'USD',
        cycle: Cycle.monthly,
        start: DateTime(y, m, 20),
      ),
      Subscription(
        id: 'demo-dropbox',
        name: 'Dropbox',
        brand: 'dropbox',
        color: 0xFF0061FF,
        amount: 11.99,
        currency: 'USD',
        cycle: Cycle.monthly,
        start: DateTime(y, m, 26),
      ),
    ];
  }

  Future<void> _save() async {
    await _prefs.setString(
        'subs_v1', jsonEncode(subs.map((e) => e.toJson()).toList()));
    await _prefs.setString(
        'purchases_v1', jsonEncode(purchases.map((e) => e.toJson()).toList()));
    await _prefs.setString('rates_v1', jsonEncode(rates));
    if (ratesUpdatedAt != null) {
      await _prefs.setString(
          'ratesUpdatedAt_v1', ratesUpdatedAt!.toIso8601String());
    }
    await _prefs.setString('ratesSource_v1', ratesSource);
    await _prefs.setDouble('usdToCny', usdToCny);
    await _prefs.setString('motionStyle_v2', motionStyle.name);
  }

  Future<void> _commit() {
    notifyListeners();
    return _save();
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> upsertSub(Subscription s) {
    final i = subs.indexWhere((e) => e.id == s.id);
    if (i >= 0) {
      subs[i] = s;
    } else {
      subs.add(s);
    }
    return _commit();
  }

  Future<void> deleteSub(String id) {
    subs.removeWhere((e) => e.id == id);
    return _commit();
  }

  Future<void> upsertPurchase(Purchase p) {
    final i = purchases.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      purchases[i] = p;
    } else {
      purchases.add(p);
    }
    return _commit();
  }

  Future<void> deletePurchase(String id) {
    purchases.removeWhere((e) => e.id == id);
    return _commit();
  }

  Future<void> setRate(double r) {
    rates['USD'] = r;
    ratesSource = '手动设置';
    ratesUpdatedAt = DateTime.now();
    ratesError = null;
    return _commit();
  }

  Future<void> setCurrencyRate(String currency, double r) {
    rates[currency] = r;
    ratesSource = '手动设置';
    ratesUpdatedAt = DateTime.now();
    ratesError = null;
    return _commit();
  }

  Future<bool> refreshLiveRates({LiveRateFetcher? fetcher}) async {
    if (isRefreshingRates) return false;
    isRefreshingRates = true;
    ratesError = null;
    notifyListeners();
    try {
      final res = await (fetcher ?? fetchLiveRatesToCny)();
      rates = {...rates, ...res.rates};
      ratesUpdatedAt = res.fetchedAt;
      ratesSource = res.source;
      isRefreshingRates = false;
      await _commit();
      return true;
    } catch (_) {
      ratesError = '实时汇率获取失败，当前沿用缓存汇率';
      isRefreshingRates = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> setMotionStyle(MotionStyle style) {
    if (motionStyle == style) return Future.value();
    motionStyle = style;
    return _commit();
  }

  Future<({int subs, int purchases})> importFromJsonString(String raw) async {
    final parsed = parseHandoverJson(raw);
    subs = parsed.subs;
    purchases = parsed.purchases;
    if (parsed.rates.isNotEmpty) {
      if (ratesUpdatedAt == null || ratesSource == '内置估算') {
        rates = {...rates, ...parsed.rates};
      } else {
        for (final e in parsed.rates.entries) {
          rates.putIfAbsent(e.key, () => e.value);
        }
      }
    }
    await _prefs.setBool('seeded_demo_v1', true);
    await _commit();
    return (subs: subs.length, purchases: purchases.length);
  }

  Future<void> clearAllData() async {
    subs = [];
    purchases = [];
    await _prefs.setBool('seeded_demo_v1', true);
    await _commit();
  }

  double cny(double amount, String currency) => toCny(amount, currency, rates);

  double usd(double amount, String currency) => toUsd(amount, currency, rates);

  /// day-of-month -> renewals
  Map<int, List<Renewal>> renewalsOfMonth(int y, int m) {
    final map = <int, List<Renewal>>{};
    for (final s in subs) {
      for (final d in s.occurrencesIn(y, m)) {
        (map[d.day] ??= []).add(Renewal(s, d));
      }
    }
    return map;
  }

  List<Renewal> renewalsOn(DateTime d) =>
      renewalsOfMonth(d.year, d.month)[d.day] ?? const [];

  double totalOf(Iterable<Renewal> rs) =>
      rs.fold(0.0, (a, r) => a + usd(r.sub.amount, r.sub.currency));

  double monthTotalUsd(int y, int m) =>
      totalOf(renewalsOfMonth(y, m).values.expand((e) => e));

  double get purchasesTotalUsd =>
      purchases.fold(0.0, (a, p) => a + usd(p.price, p.currency));

  MonthSummary summary(int y, int m, DateTime today) {
    final all = renewalsOfMonth(y, m).values.expand((e) => e).toList();
    final cur = y == today.year && m == today.month;
    if (cur) {
      final rem = all.where((r) => !r.date.isBefore(today));
      return MonthSummary(totalOf(rem), SummaryKind.remaining);
    }
    final past = DateTime(y, m).isBefore(DateTime(today.year, today.month));
    return MonthSummary(totalOf(all), past ? SummaryKind.paid : SummaryKind.due);
  }

  /// Renewals from [from] for [days] days, grouped by date.
  List<MapEntry<DateTime, List<Renewal>>> upcoming(DateTime from, int days) {
    final map = <DateTime, List<Renewal>>{};
    var y = from.year, m = from.month;
    final end = from.add(Duration(days: days));
    while (!DateTime(y, m).isAfter(end)) {
      for (final e in renewalsOfMonth(y, m).values) {
        for (final r in e) {
          if (!r.date.isBefore(from) && !r.date.isAfter(end)) {
            (map[r.date] ??= []).add(r);
          }
        }
      }
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
    }
    final keys = map.keys.toList()..sort();
    return [for (final k in keys) MapEntry(k, map[k]!)];
  }
}
