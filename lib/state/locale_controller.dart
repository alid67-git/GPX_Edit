import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the user's manually chosen app language, independent of the
/// device's system locale, persisted locally. `null` means "follow the
/// system language" (Flutter falls back to the closest supported locale,
/// or the first supported locale — Turkish — if none match).
class LocaleController extends ChangeNotifier {
  static const _key = 'app_locale_v1';

  Locale? _locale;
  Locale? get locale => _locale;

  LocaleController() {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_key);
    if (code != null) {
      _locale = Locale(code);
      notifyListeners();
    }
  }

  void setLocale(Locale? locale) {
    _locale = locale;
    notifyListeners();
    unawaited(_persist(locale));
  }

  Future<void> _persist(Locale? locale) async {
    final prefs = await SharedPreferences.getInstance();
    if (locale == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, locale.languageCode);
    }
  }
}
