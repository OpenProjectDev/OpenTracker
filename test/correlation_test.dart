import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/stats/correlation.dart';

void main() {
  test('perfectly correlated series return r = 1', () {
    final a = [1.0, 2.0, 3.0, 4.0, 5.0];
    final b = [2.0, 4.0, 6.0, 8.0, 10.0];
    expect(pearsonCorrelation(a, b), closeTo(1.0, 1e-9));
  });

  test('perfectly inversely correlated series return r = -1', () {
    final a = [1.0, 2.0, 3.0, 4.0, 5.0];
    final b = [5.0, 4.0, 3.0, 2.0, 1.0];
    expect(pearsonCorrelation(a, b), closeTo(-1.0, 1e-9));
  });

  test('unrelated (orthogonal) series return r close to 0', () {
    final a = [1.0, -1.0, 1.0, -1.0];
    final b = [1.0, 1.0, -1.0, -1.0];
    expect(pearsonCorrelation(a, b), closeTo(0.0, 1e-9));
  });

  test('zero-variance series (no variation) return null, not 0 or NaN', () {
    final a = [5.0, 5.0, 5.0, 5.0];
    final b = [1.0, 2.0, 3.0, 4.0];
    expect(pearsonCorrelation(a, b), isNull);
  });

  test('fewer than 2 points returns null', () {
    expect(pearsonCorrelation([1.0], [2.0]), isNull);
    expect(pearsonCorrelation([], []), isNull);
  });

  test('describeCorrelationStrength labels magnitude and sign', () {
    expect(describeCorrelationStrength(0.85), 'strong positive');
    expect(describeCorrelationStrength(-0.85), 'strong negative');
    expect(describeCorrelationStrength(0.55), 'moderate positive');
    expect(describeCorrelationStrength(0.35), 'weak positive');
    expect(describeCorrelationStrength(0.15), 'very weak positive');
    expect(describeCorrelationStrength(0.05), 'negligible');
  });
}
