import 'package:flutter/widgets.dart';

import '../services/bs_calendar.dart';
import 'launch_copy.dart';

extension BsCalendarLabels on BuildContext {
  String bsNumber(int number) {
    final text = number.toString();
    return usesNepali
        ? text.replaceAllMapped(
            RegExp('[0-9]'), (match) => '०१२३४५६७८९'[int.parse(match[0]!)])
        : text;
  }

  String bsMonthName(int month) => (usesNepali
      ? const [
          'वैशाख',
          'जेठ',
          'असार',
          'साउन',
          'भदौ',
          'असोज',
          'कार्तिक',
          'मंसिर',
          'पुस',
          'माघ',
          'फागुन',
          'चैत'
        ]
      : const [
          'Baisakh',
          'Jestha',
          'Asar',
          'Shrawan',
          'Bhadra',
          'Asoj',
          'Kartik',
          'Mangsir',
          'Poush',
          'Magh',
          'Falgun',
          'Chaitra'
        ])[month - 1];

  List<String> get bsWeekdays => usesNepali
      ? const ['आ', 'सो', 'मं', 'बु', 'बि', 'शु', 'श']
      : const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  String bsMonthYear(BsDay date) {
    final month = bsMonthName(date.month);
    final year = bsNumber(date.year);
    return usesNepali ? '$month $year वि.सं.' : '$month $year BS';
  }

  String bsDate(BsDay date) => '${bsNumber(date.day)} ${bsMonthYear(date)}';
}
