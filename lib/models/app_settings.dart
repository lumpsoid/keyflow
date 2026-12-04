import 'package:flutter/material.dart' show ThemeMode;

import 'profile.dart';
import 'profiles.dart';

class AppSettings {
  AppSettings({
    this.themeMode = ThemeMode.system,
    Profiles? profiles,
    this.haptics = true,
    this.liveWpm = true,
  }) : profiles = profiles ?? Profiles(const []);

  final ThemeMode themeMode;

  /// Every profile; language, word list and mode belong to each.
  final Profiles profiles;

  /// The profile being practised in.
  Profile get profile => profiles.active;

  /// Buzz lightly on a wrong keystroke.
  final bool haptics;

  /// Show the running wpm while typing.
  final bool liveWpm;

  /// With the active profile replaced by [profile].
  AppSettings withProfile(Profile profile) =>
      copyWith(profiles: profiles.edit(profile));

  AppSettings copyWith({
    ThemeMode? themeMode,
    Profiles? profiles,
    bool? haptics,
    bool? liveWpm,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    profiles: profiles ?? this.profiles,
    haptics: haptics ?? this.haptics,
    liveWpm: liveWpm ?? this.liveWpm,
  );
}
