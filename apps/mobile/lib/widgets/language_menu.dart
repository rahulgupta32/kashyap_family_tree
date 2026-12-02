import 'package:flutter/material.dart';

import '../localization/launch_copy.dart';

class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key, required this.onSelected});

  final ValueChanged<Locale> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<Locale>(
        tooltip: context.launchText(ne: 'भाषा बदल्नुहोस्', en: 'Change language'),
        icon: const Icon(Icons.language),
        initialValue: Localizations.localeOf(context),
        onSelected: onSelected,
        itemBuilder: (_) => const [
          PopupMenuItem(value: Locale('ne'), child: Text('नेपाली')),
          PopupMenuItem(value: Locale('en'), child: Text('English')),
        ],
      );
}
