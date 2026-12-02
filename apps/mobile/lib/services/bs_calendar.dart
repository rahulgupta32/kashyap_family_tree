import 'bs_calendar_data.dart';
import 'calendar_time.dart';

class BsDay {
  const BsDay(this.year, this.month, this.day);

  final int year, month, day;

  static Iterable<int> get supportedYears => bsMonths.keys;
  static BsDay get first => BsDay(supportedYears.first, 1, 1);
  static BsDay get last {
    final year = supportedYears.last;
    final months = bsMonths[year]!;
    return BsDay(year, months.length, months.last);
  }

  int? get daysInMonth {
    final months = bsMonths[year];
    if (months == null || month < 1 || month > months.length) return null;
    return months[month - 1];
  }

  static BsDay? parse(String input) {
    final latin = input.trim().replaceAllMapped(
          RegExp('[०-९]'),
          (match) => '०१२३४५६७८९'.indexOf(match[0]!).toString(),
        );
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(latin)) return null;
    final parts = latin.split('-').map(int.parse).toList();
    final date = BsDay(parts[0], parts[1], parts[2]);
    final length = date.daysInMonth;
    return length != null && date.day >= 1 && date.day <= length ? date : null;
  }

  String get iso =>
      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  DateTime? get ad {
    final months = bsMonths[year];
    if (months == null ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > months[month - 1]) {
      return null;
    }
    var offset = day - 1;
    for (final entry in bsMonths.entries) {
      if (entry.key == year) break;
      offset += entry.value.reduce((a, b) => a + b);
    }
    for (var i = 0; i < month - 1; i++) {
      offset += months[i];
    }
    return bsEpochAd.add(Duration(days: offset));
  }

  static BsDay? fromAd(DateTime day) {
    var offset =
        DateTime.utc(day.year, day.month, day.day).difference(bsEpochAd).inDays;
    if (offset < 0) return null;
    for (final entry in bsMonths.entries) {
      for (var i = 0; i < entry.value.length; i++) {
        final span = entry.value[i];
        if (offset < span) return BsDay(entry.key, i + 1, offset + 1);
        offset -= span;
      }
    }
    return null;
  }

  static BsDay? today([DateTime? now]) =>
      fromAd(nepalWallClock(now ?? DateTime.now()));
}
