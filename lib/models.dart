enum Cycle { weekly, monthly, quarterly, yearly }

String cycleLabel(Cycle c) => switch (c) {
      Cycle.weekly => '每周',
      Cycle.monthly => '每月',
      Cycle.quarterly => '每季度',
      Cycle.yearly => '每年',
    };

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    required this.brand,
    required this.color,
    required this.amount,
    required this.currency,
    required this.cycle,
    required this.start,
    this.startsOn,
    this.letter = '',
    this.note = '',
  });

  final String id;
  final String name;
  final String brand;
  final int color;
  final double amount;
  final String currency;
  final Cycle cycle;

  /// Anchor charge date (recent or next charge day); recurrences follow [cycle].
  final DateTime start;

  /// Optional activation date. Dates strictly before [startsOn] are excluded.
  /// When null, the subscription is already active both before and after [start].
  final DateTime? startsOn;

  /// Optional single-letter override for custom brand icon.
  final String letter;
  final String note;

  Subscription copyWith({
    String? name,
    String? brand,
    int? color,
    double? amount,
    String? currency,
    Cycle? cycle,
    DateTime? start,
    DateTime? startsOn,
    bool clearStartsOn = false,
    String? letter,
    String? note,
  }) =>
      Subscription(
        id: id,
        name: name ?? this.name,
        brand: brand ?? this.brand,
        color: color ?? this.color,
        amount: amount ?? this.amount,
        currency: currency ?? this.currency,
        cycle: cycle ?? this.cycle,
        start: start ?? this.start,
        startsOn: clearStartsOn ? null : (startsOn ?? this.startsOn),
        letter: letter ?? this.letter,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'color': color,
        'amount': amount,
        'currency': currency,
        'cycle': cycle.name,
        'start': dateOnly(start).toIso8601String(),
        if (startsOn != null) 'startsOn': dateOnly(startsOn!).toIso8601String(),
        if (letter.isNotEmpty) 'letter': letter,
        'note': note,
      };

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        id: j['id'] as String,
        name: j['name'] as String,
        brand: j['brand'] as String? ?? 'custom',
        color: (j['color'] as num?)?.toInt() ?? 0xFF5B5BD6,
        amount: (j['amount'] as num).toDouble(),
        currency: j['currency'] as String? ?? 'USD',
        cycle: Cycle.values.firstWhere((c) => c.name == j['cycle'],
            orElse: () => Cycle.monthly),
        start: DateTime.parse(j['start'] as String),
        startsOn: j['startsOn'] == null
            ? null
            : DateTime.parse(j['startsOn'] as String),
        letter: j['letter'] as String? ?? '',
        note: j['note'] as String? ?? '',
      );

  /// All charge dates of this subscription inside the given month.
  List<DateTime> occurrencesIn(int year, int month) {
    final first = DateTime(year, month, 1);
    final lastDay = DateTime(year, month + 1, 0).day;
    final s = dateOnly(start);
    final activeFrom = startsOn == null ? null : dateOnly(startsOn!);
    bool eligible(DateTime d) => activeFrom == null || !d.isBefore(activeFrom);

    final out = <DateTime>[];
    switch (cycle) {
      case Cycle.weekly:
        final diff = daysBetween(s, first);
        var n = (diff / 7).floor();
        while (true) {
          final d = DateTime(s.year, s.month, s.day + 7 * n);
          if (d.year > year || (d.year == year && d.month > month)) break;
          if (d.year == year && d.month == month && eligible(d)) out.add(d);
          n++;
        }
      case Cycle.monthly:
      case Cycle.quarterly:
      case Cycle.yearly:
        final step = switch (cycle) {
          Cycle.monthly => 1,
          Cycle.quarterly => 3,
          Cycle.yearly => 12,
          Cycle.weekly => 1,
        };
        final md = (year - s.year) * 12 + (month - s.month);
        if (md % step != 0) break;
        final d = DateTime(year, month, s.day > lastDay ? lastDay : s.day);
        if (eligible(d)) out.add(d);
    }
    return out;
  }
}

class Renewal {
  const Renewal(this.sub, this.date);
  final Subscription sub;
  final DateTime date;
}

/// One-off purchased ("买断") software.
class Purchase {
  const Purchase({
    required this.id,
    required this.name,
    required this.brand,
    required this.color,
    required this.price,
    required this.currency,
    required this.date,
    this.note = '',
  });

  final String id;
  final String name;
  final String brand;
  final int color;
  final double price;
  final String currency;
  final DateTime date;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'color': color,
        'price': price,
        'currency': currency,
        'date': dateOnly(date).toIso8601String(),
        'note': note,
      };

  factory Purchase.fromJson(Map<String, dynamic> j) => Purchase(
        id: j['id'] as String,
        name: j['name'] as String,
        brand: j['brand'] as String? ?? 'custom',
        color: (j['color'] as num?)?.toInt() ?? 0xFF5B5BD6,
        price: (j['price'] as num).toDouble(),
        currency: j['currency'] as String? ?? 'USD',
        date: DateTime.parse(j['date'] as String),
        note: j['note'] as String? ?? '',
      );
}
