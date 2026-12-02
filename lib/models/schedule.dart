import 'period.dart';

export 'period.dart' show dateOnly;

/// A tracker's schedule (developer, 2026-11-08). Without one (the default),
/// entries come freely and each module's goal is judged on each entry. With
/// one, each goal is judged on a span's entries:
///
/// - [unit] and [length]: a number of days, weeks or months (3 days, 2
///   weeks). `custom` (N days counted from the tracker's creation) is the
///   first editor's; it is still read, but the editor no longer offers it.
/// - [basis]: fixed spans (weeks Saturday to Friday in the Jalali calendar,
///   Monday to Sunday in the Gregorian; calendar months) or rolling ones
///   (any span of that length, ending now).
/// - [onePerSpan]: a span takes one entry; a second one edits it instead.
///
/// There is no due or missed tracking: this is a measurement app, not a
/// habit tracker (developer, 2026-11-08).
/// The longest span the editor takes, in its unit (audit: a huge length
/// wrapped DateTime silently).
const int kMaxSpanLength = 999;

class TrackerSchedule {
  const TrackerSchedule({
    this.unit = PeriodUnit.week,
    this.length = 1,
    this.basis = PeriodBasis.calendar,
    this.onePerSpan = false,
  });

  final PeriodUnit unit;
  final int length;
  final PeriodBasis basis;
  final bool onePerSpan;

  TrackerSchedule copyWith({PeriodUnit? unit, int? length, PeriodBasis? basis, bool? onePerSpan}) => TrackerSchedule(
        unit: unit ?? this.unit,
        length: length ?? this.length,
        basis: basis ?? this.basis,
        onePerSpan: onePerSpan ?? this.onePerSpan,
      );

  Map<String, Object?> toJson() => {
        'unit': unit.name,
        'length': length,
        'basis': basis.name,
        'onePerSpan': onePerSpan,
      };

  /// Null for a schedule of the first model (phased rhythms), which has no
  /// counterpart here.
  static TrackerSchedule? fromJson(Map<String, Object?> json) {
    if (json['unit'] is! String) return null;
    final length = json['length'] as int? ?? 1;
    return TrackerSchedule(
      unit: periodUnitFromName(json['unit'] as String),
      length: length.clamp(1, kMaxSpanLength),
      basis: periodBasisFromName(json['basis'] as String? ?? 'calendar'),
      onePerSpan: json['onePerSpan'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TrackerSchedule &&
      other.unit == unit &&
      other.length == length &&
      other.basis == basis &&
      other.onePerSpan == onePerSpan;

  @override
  int get hashCode => Object.hash(unit, length, basis, onePerSpan);
}
