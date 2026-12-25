import 'package:intl/intl.dart';

const currencies = ['USD', 'CNY', 'EUR', 'GBP', 'JPY', 'HKD'];

/// Default exchange rates (1 unit of currency -> CNY).
const defaultRatesToCny = <String, double>{
  'CNY': 1.0,
  'USD': 7.2,
  'EUR': 7.8,
  'GBP': 9.1,
  'HKD': 0.92,
  'JPY': 0.046,
};

String currencySymbol(String c) =>
    const {
      'USD': '\$',
      'CNY': '¥',
      'EUR': '€',
      'GBP': '£',
      'JPY': 'JP¥',
      'HKD': 'HK\$',
    }[c] ??
    c;

double toCny(double amount, String currency, Map<String, double> rates) {
  if (currency == 'CNY') return amount;
  return amount * (rates[currency] ?? defaultRatesToCny[currency] ?? 7.2);
}

double toUsd(double amount, String currency, Map<String, double> rates) {
  if (currency == 'USD') return amount;
  final usdRate = rates['USD'] ?? defaultRatesToCny['USD']!;
  return toCny(amount, currency, rates) / usdRate;
}

final _two = NumberFormat('#,##0.00');
final _zero = NumberFormat('#,##0');

String fmtMoney(double v, {String symbol = '\$', bool decimals = true}) =>
    '$symbol${decimals ? _two.format(v) : _zero.format(v)}';

String fmtIn(double v, String currency) => fmtMoney(v,
    symbol: currencySymbol(currency), decimals: currency != 'JPY');
