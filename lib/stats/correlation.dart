import 'dart:math' as math;

/// Pearson correlation coefficient between two equal-length series, or
/// `null` when it's undefined (fewer than 2 points, or either series has
/// zero variance — e.g. a tracker with no variation over the range).
/// Deliberately returns `null` rather than 0 or NaN in that case: "no
/// correlation" and "not enough variation to tell" are different facts, and
/// silently reporting 0 for the latter would misrepresent it as the former.
double? pearsonCorrelation(List<double> a, List<double> b) {
  assert(a.length == b.length, 'series must be the same length, aligned by day');
  final n = a.length;
  if (n < 2) return null;

  final meanA = a.reduce((x, y) => x + y) / n;
  final meanB = b.reduce((x, y) => x + y) / n;

  var covariance = 0.0;
  var varianceA = 0.0;
  var varianceB = 0.0;
  for (var i = 0; i < n; i++) {
    final da = a[i] - meanA;
    final db = b[i] - meanB;
    covariance += da * db;
    varianceA += da * da;
    varianceB += db * db;
  }

  if (varianceA == 0 || varianceB == 0) return null;
  return covariance / math.sqrt(varianceA * varianceB);
}

/// A plain-language label for |r|, using the conventional Cohen-style
/// thresholds (0.1/0.3/0.5/0.7) — not a guess, a standard convention for
/// interpreting correlation magnitude.
String describeCorrelationStrength(double r) {
  final magnitude = r.abs();
  final strength = magnitude >= 0.7
      ? 'strong'
      : magnitude >= 0.5
          ? 'moderate'
          : magnitude >= 0.3
              ? 'weak'
              : magnitude >= 0.1
                  ? 'very weak'
                  : 'negligible';
  if (magnitude < 0.1) return strength;
  return '$strength ${r >= 0 ? 'positive' : 'negative'}';
}
