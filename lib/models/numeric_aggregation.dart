/// How a tracker's primary number module combines into one number per period.
/// Different measurements want different aggregates: weight or blood
/// pressure want the latest reading or an average, steps or water intake
/// want a sum, a personal best wants a max.
enum NumericAggregation { sum, average, min, max, latest }

NumericAggregation numericAggregationFromName(String name) => NumericAggregation.values
    .firstWhere((e) => e.name == name, orElse: () => NumericAggregation.latest);

num aggregate(NumericAggregation mode, List<num> values) {
  if (values.isEmpty) return 0;
  // Copy into a freshly-typed List<num>: if the caller passed a List<double>,
  // its reified element type makes `.reduce` demand a `double Function(double,
  // double)` even though this parameter's static type is List<num> — a classic
  // Dart covariance footgun. A fresh List<num> sidesteps it.
  final list = List<num>.of(values);
  switch (mode) {
    case NumericAggregation.sum:
      return list.fold<num>(0, (a, b) => a + b);
    case NumericAggregation.average:
      return list.fold<num>(0, (a, b) => a + b) / list.length;
    case NumericAggregation.min:
      return list.reduce((a, b) => a < b ? a : b);
    case NumericAggregation.max:
      return list.reduce((a, b) => a > b ? a : b);
    case NumericAggregation.latest:
      return list.last;
  }
}
