import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String formatScore(double s) => NumberFormat('#,##0.00').format(s);

String formatDistance(double meters) {
  if (meters >= 1000) return '${NumberFormat('#,##0.00').format(meters / 1000)} km';
  return '${meters.toStringAsFixed(1)} m';
}

String formatTime(int millis) =>
    DateFormat('d MMM yyyy, h:mm a').format(DateTime.fromMillisecondsSinceEpoch(millis));

/// Marker colour by score. Scores can be huge negative numbers, so the colour
/// is based on the RANK of the score (red = lowest, green = highest).
class ScoreScale {
  final List<double> _sorted;
  ScoreScale(Iterable<double> scores) : _sorted = (scores.toList()..sort());

  double position(double score) {
    final n = _sorted.length;
    if (n < 2) return 0.5;
    var below = 0;
    var upTo = 0;
    for (final s in _sorted) {
      if (s < score) below++;
      if (s <= score) upTo++;
    }
    final mid = (below + (upTo - 1)) / 2.0; // middle of tied scores
    final t = mid / (n - 1);
    if (t < 0) return 0;
    if (t > 1) return 1;
    return t;
  }

  Color color(double score) =>
      HSVColor.fromAHSV(1, position(score) * 120, 0.85, 0.80).toColor();
}
