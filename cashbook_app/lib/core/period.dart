import 'package:intl/intl.dart';

/// The period chips (spec §3.2).
enum PeriodKind { all, day, week, month, year }

/// The period on screen: its kind, and any day inside it.
class Period {
  const Period(this.kind, this.at);
  final PeriodKind kind;
  final DateTime at;

  /// The first moment of the period and the first moment after it;
  /// null for "All".
  (DateTime, DateTime)? get range {
    final DateTime(year: y, month: m, day: d) = at;
    switch (kind) {
      case PeriodKind.all:
        return null;
      case PeriodKind.day:
        return (DateTime(y, m, d), DateTime(y, m, d + 1));
      case PeriodKind.week:
        // A week runs Saturday to Friday.
        final saturday = d - (at.weekday - DateTime.saturday) % 7;
        return (DateTime(y, m, saturday), DateTime(y, m, saturday + 7));
      case PeriodKind.month:
        return (DateTime(y, m), DateTime(y, m + 1));
      case PeriodKind.year:
        return (DateTime(y), DateTime(y + 1));
    }
  }

  /// One period earlier (-1) or later (1).
  Period step(int by) {
    final DateTime(year: y, month: m, day: d) = at;
    return Period(kind, switch (kind) {
      PeriodKind.all => at,
      PeriodKind.day => DateTime(y, m, d + by),
      PeriodKind.week => DateTime(y, m, d + 7 * by),
      // The 1st, so that 31 January + 1 month is not March.
      PeriodKind.month => DateTime(y, m + by),
      PeriodKind.year => DateTime(y + by, m),
    });
  }
}

// Dates and times are written in English, with English digits, in both
// languages.

/// "01-Nov-2026"
String barDate(DateTime d) => DateFormat('dd-MMM-yyyy', 'en_US').format(d);

/// "Sat"
String weekdayName(DateTime d) => DateFormat('EEE', 'en_US').format(d);

/// "Sat, 21 Nov 2026"
String dayTitle(DateTime d) =>
    DateFormat('EEE, dd MMM yyyy', 'en_US').format(d);

/// "11:49 PM"
String clockTime(DateTime d) => DateFormat('h:mm a', 'en_US').format(d);
