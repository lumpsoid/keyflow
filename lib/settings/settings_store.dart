import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/language.dart';
import '../models/practice_mode.dart';
import '../models/profile.dart';
import '../models/profiles.dart';
import '../models/word_list.dart';

/// Keeps [AppSettings] on the device and notifies when they change.
class SettingsStore extends ValueNotifier<AppSettings> {
  SettingsStore(this._prefs) : super(_read(_prefs));

  static const _profilesKey = 'profiles.v1';

  final SharedPreferences _prefs;

  static AppSettings _read(SharedPreferences prefs) {
    final defaults = AppSettings();
    return AppSettings(
      themeMode:
          ThemeMode.values.asNameMap()[prefs.getString('theme')] ??
          defaults.themeMode,
      profiles: Profiles(
        _readProfiles(prefs),
        activeId: prefs.getInt('profile'),
      ),
      haptics: prefs.getBool('haptics') ?? defaults.haptics,
      liveWpm: prefs.getBool('liveWpm') ?? defaults.liveWpm,
    );
  }

  static List<Profile> _readProfiles(SharedPreferences prefs) {
    final raw = prefs.getString(_profilesKey);
    if (raw != null) {
      try {
        return [
          for (final p in jsonDecode(raw) as List)
            Profile.fromJson((p as Map).cast<String, Object?>()),
        ];
      } on Object {
        // Unreadable profiles start over from the settings before them.
      }
    }
    // Before profiles there was one set of these; it becomes profile 0,
    // which results recorded before profiles belong to.
    final language =
        Language.values.asNameMap()[prefs.getString('language')] ??
        Language.english;
    return [
      Profile(
        id: 0,
        name: language.label,
        language: language,
        wordList:
            WordList.values.asNameMap()[prefs.getString('wordList')] ??
            WordList.common200,
        mode: PracticeMode.parse(prefs.getString('mode') ?? ''),
      ),
    ];
  }

  void update(AppSettings settings) {
    value = settings;
    _prefs
      ..setString('theme', settings.themeMode.name)
      ..setString(
        _profilesKey,
        jsonEncode([for (final p in settings.profiles.all) p.toJson()]),
      )
      ..setInt('profile', settings.profile.id)
      ..setBool('haptics', settings.haptics)
      ..setBool('liveWpm', settings.liveWpm);
  }
}
