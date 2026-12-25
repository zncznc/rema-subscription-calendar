import 'dart:ui';

/// Layout constants measured from the reference recording.
/// 1 unit = 1 "tile px" of the analysed crop; [k] converts units to dp.
class Geo {
  const Geo(this.k);
  final double k;

  /// Calendar card (including the spiral-ring overhang on top).
  double get w => 270 * k;
  double get h => 286 * k;
  double get bodyTop => 14 * k;
  double get pad => 12.5 * k;
  double get colW => (270 - 25) * k / 7;
  double get rowY0 => 94 * k;
  double get pitch => 33.5 * k;

  /// Space above the card taken by the amount block (the paper covers it).
  double get topExtra => 104 * k;
  double get stageH => topExtra + h;

  /// Amount / label centres relative to the card top.
  double get amountCy => -74 * k;
  double get labelCy => -38 * k;

  Offset cellCenter(int row, int col) =>
      Offset(pad + colW * col + colW / 2, rowY0 + pitch * row);
}
