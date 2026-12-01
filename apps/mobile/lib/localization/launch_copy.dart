import 'package:flutter/widgets.dart';

extension LaunchCopy on BuildContext {
  bool get usesNepali => Localizations.maybeLocaleOf(this)?.languageCode == 'ne';

  String launchText({required String ne, required String en}) =>
      usesNepali ? ne : en;
}
