import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rema_calendar/handover_io.dart';
import 'package:rema_calendar/main.dart';
import 'package:rema_calendar/models.dart';
import 'package:rema_calendar/rate_service.dart';
import 'package:rema_calendar/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Generic demo seed loads cleanly and obeys calendar recurrence',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();

    expect(store.subs.length, 6);
    expect(store.purchases, isEmpty);
    final now = dateOnly(DateTime.now());
    final map = store.renewalsOfMonth(now.year, now.month);
    expect(map[12]?.length, 3);
    expect(store.subs.any((s) => s.name == 'Notion'), isTrue);
    expect(store.subs.any((s) => s.name == 'Spotify'), isTrue);
    expect(store.subs.any((s) => s.name == 'Figma'), isTrue);
    expect(store.subs.any((s) => s.name == 'Netflix'), isTrue);
    expect(store.subs.any((s) => s.name == 'iCloud+'), isTrue);
    expect(store.subs.any((s) => s.name == 'Dropbox'), isTrue);
  });

  test('One-click handover JSON import and export round-trip cleanly',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();

    const fixtureJson = '''
{
  "fieldNotes": "test fixture",
  "rates": { "USD": 7.2, "HKD": 0.92, "EUR": 7.8 },
  "subscriptions": [
    {
      "name": "Alpha Cloud",
      "amount": 5.5,
      "currency": "USD",
      "cycleMonths": 1,
      "anchorDate": "2026-12-26",
      "startsOn": null,
      "color": "#0e7490",
      "letter": "A",
      "note": "Server node"
    },
    {
      "name": "Beta AI",
      "amount": 19.99,
      "currency": "USD",
      "cycleMonths": 1,
      "anchorDate": "2027-01-16",
      "startsOn": "2027-01-16",
      "color": "#111111",
      "letter": "B",
      "note": "Paused until Jan"
    },
    {
      "name": "Gamma SIM",
      "amount": 9,
      "currency": "HKD",
      "cycleMonths": 3,
      "anchorDate": "2027-01-31",
      "startsOn": "2027-01-31",
      "color": "#7c3aed",
      "letter": "G",
      "note": "Quarterly plan"
    },
    {
      "name": "Delta Free",
      "amount": 0,
      "currency": "USD",
      "cycleMonths": 12,
      "anchorDate": "2027-01-09",
      "startsOn": "2027-01-09",
      "color": "#f59e0b",
      "letter": "D",
      "note": "Free tier reminder"
    }
  ],
  "lifetime": [
    {
      "name": "PixelCraft",
      "price": 29.0,
      "currency": "USD",
      "date": "2026-11-10",
      "color": "#2563eb",
      "note": "One-time purchase"
    }
  ]
}
''';

    final count = await store.importFromJsonString(fixtureJson);
    expect(count.subs, 4);
    expect(count.purchases, 1);
    expect(store.rates['HKD'], 0.92);
    expect(store.rates['USD'], 7.2);

    final alpha = store.subs.firstWhere((s) => s.name == 'Alpha Cloud');
    final beta = store.subs.firstWhere((s) => s.name == 'Beta AI');
    final gamma = store.subs.firstWhere((s) => s.name == 'Gamma SIM');
    final delta = store.subs.firstWhere((s) => s.name == 'Delta Free');

    expect(alpha.color, 0xFF0E7490);
    expect(alpha.letter, 'A');
    expect(alpha.occurrencesIn(2026, 11), [DateTime(2026, 11, 26)]);
    expect(alpha.occurrencesIn(2026, 12), [DateTime(2026, 12, 26)]);
    expect(alpha.occurrencesIn(2027, 1), [DateTime(2027, 1, 26)]);

    expect(beta.occurrencesIn(2026, 12), isEmpty);
    expect(beta.occurrencesIn(2027, 1), [DateTime(2027, 1, 16)]);

    expect(gamma.currency, 'HKD');
    expect(gamma.occurrencesIn(2026, 12), isEmpty);
    expect(gamma.occurrencesIn(2027, 1), [DateTime(2027, 1, 31)]);
    expect(gamma.occurrencesIn(2027, 2), isEmpty);
    expect(gamma.occurrencesIn(2027, 4), [DateTime(2027, 4, 30)]);

    expect(delta.amount, 0.0);
    expect(delta.occurrencesIn(2026, 12), isEmpty);
    expect(delta.occurrencesIn(2027, 1), [DateTime(2027, 1, 9)]);
    expect(delta.occurrencesIn(2027, 2), isEmpty);

    // Export and re-import round-trip.
    final exported = exportHandoverJson(store);
    final fresh = AppStore();
    SharedPreferences.setMockInitialValues({});
    await fresh.load();
    final reCount = await fresh.importFromJsonString(exported);
    expect(reCount.subs, 4);
    expect(reCount.purchases, 1);
    expect(fresh.subs.firstWhere((s) => s.name == 'Gamma SIM').cycle,
        Cycle.quarterly);
    expect(fresh.purchases.single.name, 'PixelCraft');
    expect(fresh.purchases.single.price, 29.0);

    // Invalid JSON throws FormatException.
    expect(() => parseHandoverJson('{bad json'), throwsFormatException);
    expect(() => parseHandoverJson('{"other":[]}'), throwsFormatException);
  });

  test('AppStore persists edits and handles live rate refresh + fallback',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();

    final ok = await store.refreshLiveRates(
      fetcher: () async => LiveRatesResult(
        rates: const {
          'CNY': 1.0,
          'USD': 6.68,
          'HKD': 0.85,
          'EUR': 7.15,
          'GBP': 8.54,
          'JPY': 0.041,
        },
        source: 'TestAPI',
        fetchedAt: DateTime(2026, 12, 25, 15, 20),
      ),
    );
    expect(ok, isTrue);
    expect(store.rates['USD'], 6.68);
    expect(store.rates['HKD'], 0.85);
    expect(store.ratesSource, 'TestAPI');
    expect(store.ratesUpdatedAt, DateTime(2026, 12, 25, 15, 20));

    final failOk = await store.refreshLiveRates(
      fetcher: () async => throw Exception('offline'),
    );
    expect(failOk, isFalse);
    expect(store.rates['USD'], 6.68);
    expect(store.ratesError, isNotNull);

    final reloaded = AppStore();
    await reloaded.load();
    expect(reloaded.rates['USD'], 6.68);
    expect(reloaded.ratesSource, 'TestAPI');

    await reloaded.setRate(7.35);
    expect(reloaded.usdToCny, 7.35);
    expect(reloaded.ratesSource, '手动设置');

    final added = Subscription(
      id: 'test-add',
      name: 'Cursor',
      brand: 'custom',
      color: 0xFF111114,
      amount: 20,
      currency: 'USD',
      cycle: Cycle.monthly,
      start: dateOnly(DateTime.now()),
    );
    await reloaded.upsertSub(added);
    expect(reloaded.subs.any((s) => s.id == 'test-add'), isTrue);
    await reloaded.deleteSub('test-add');
    expect(reloaded.subs.any((s) => s.id == 'test-add'), isFalse);
  });

  testWidgets('HomePage renders demo data, import sheet, rates, and motions',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();

    await tester.pumpWidget(RemaApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('订阅'), findsOneWidget);
    expect(find.text('即将续费'), findsOneWidget);
    expect(find.text('买断'), findsOneWidget);
    expect(find.textContaining('≈ ¥'), findsOneWidget);
    expect(find.text('Notion'), findsWidgets);
    expect(find.text('Spotify'), findsWidgets);

    // Open one-click import / backup sheet (scroll into view first)
    await tester.ensureVisible(find.text('导入 / 备份'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('导入 / 备份'));
    await tester.pumpAndSettle();
    expect(find.text('一键导入 / 备份数据'), findsOneWidget);
    expect(find.text('从文件一键导入 (.json)'), findsOneWidget);
    expect(find.text('从剪贴板一键导入 JSON'), findsOneWidget);
    await tester.tapAt(const Offset(50, 50));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SingleChildScrollView).first,
        const Offset(0, 500));
    await tester.pumpAndSettle();

    // Buyout page empty state
    await tester.tap(find.text('买断'));
    await tester.pumpAndSettle();
    expect(find.text('买断软件'), findsOneWidget);
    expect(find.text('还没有记录买断软件'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
    await tester.pumpAndSettle();

    // Open rate sheet and check multi-currency live rate section
    await tester.tap(find.textContaining('≈ ¥'));
    await tester.pumpAndSettle();
    expect(find.text('实时汇率（兑 CNY）'), findsOneWidget);
    expect(find.textContaining('HKD ¥'), findsOneWidget);
    expect(find.text('刷新'), findsOneWidget);
    await tester.tap(find.text('Material 3 原生'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rema 卷轴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();

    // Default Rema paper-roll flip
    final nextMonth =
        DateTime(DateTime.now().year, DateTime.now().month + 1).month;
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(find.text('$nextMonth月应付'), findsOneWidget);

    // Switch to M3 and open Container Transform day card
    await store.setMotionStyle(MotionStyle.material);
    await tester.pumpAndSettle();
    await tester.tap(find.text('16').last);
    await tester.pumpAndSettle();
    expect(find.text('在此日添加订阅'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
  });

  testWidgets('Handles zero initial viewport size without negative padding',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size.zero),
        child: RemaApp(store: store),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
