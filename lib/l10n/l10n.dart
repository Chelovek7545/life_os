import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'app_localizations.dart';
import 'app_localizations_ru.dart';

final _defaultLocalizations = AppLocalizationsRu();

extension AppLocalizationContext on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? _defaultLocalizations;

  DateFormat dateFormat(String skeleton) {
    final locale = Localizations.localeOf(this).toString();
    return DateFormat(
      skeleton,
      DateFormat.localeExists(locale) ? locale : 'en_US',
    );
  }
}
