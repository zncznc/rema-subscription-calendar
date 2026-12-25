import 'dart:async';
import 'dart:convert';
import 'dart:io';

class LiveRatesResult {
  const LiveRatesResult({
    required this.rates,
    required this.source,
    required this.fetchedAt,
  });

  /// Map of currency code -> CNY per 1 unit of that currency.
  final Map<String, double> rates;
  final String source;
  final DateTime fetchedAt;
}

typedef LiveRateFetcher = Future<LiveRatesResult> Function();

const _tracked = ['USD', 'EUR', 'GBP', 'HKD', 'JPY'];

Future<Map<String, double>> _fetchFrom(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final req = await client.getUrl(Uri.parse(url)).timeout(
          const Duration(seconds: 6),
        );
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final resp = await req.close().timeout(const Duration(seconds: 6));
    if (resp.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${resp.statusCode}', uri: Uri.parse(url));
    }
    final body = await utf8.decoder
        .bind(resp)
        .join()
        .timeout(const Duration(seconds: 6));
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final raw = decoded['rates'] as Map<String, dynamic>?;
    if (raw == null) {
      throw const FormatException('Missing rates field');
    }

    final parsed = <String, double>{'CNY': 1.0};
    for (final code in _tracked) {
      final v = (raw[code] as num?)?.toDouble();
      if (v != null && v > 0) {
        parsed[code] = 1.0 / v;
      }
    }
    if (!parsed.containsKey('USD') || !parsed.containsKey('HKD')) {
      throw const FormatException('Incomplete rates response');
    }
    return parsed;
  } finally {
    client.close(force: true);
  }
}

/// Fetches live exchange rates (currency -> CNY) using free no-key APIs.
/// Tries ExchangeRate-API first, then falls back to Frankfurter.
Future<LiveRatesResult> fetchLiveRatesToCny() async {
  const endpoints = <(String, String)>[
    ('ExchangeRate-API', 'https://open.er-api.com/v6/latest/CNY'),
    (
      'Frankfurter',
      'https://api.frankfurter.dev/v1/latest?base=CNY&symbols=USD,EUR,GBP,HKD,JPY'
    ),
  ];

  Object? lastError;
  for (final (label, url) in endpoints) {
    try {
      final rates = await _fetchFrom(url);
      return LiveRatesResult(
        rates: rates,
        source: label,
        fetchedAt: DateTime.now(),
      );
    } catch (e) {
      lastError = e;
    }
  }
  throw lastError ?? Exception('Failed to fetch live exchange rates');
}
