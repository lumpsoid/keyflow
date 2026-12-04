import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../history/history.dart';
import '../history/history_store.dart';
import '../models/language.dart';
import '../models/practice_mode.dart';
import '../models/practice_result.dart';
import '../models/practice_text.dart';
import '../models/profile.dart';
import '../models/round_outcome.dart';
import '../settings/settings_store.dart';
import '../texts/text_library.dart';
import '../typing/typing_session.dart';

/// Runs practice rounds: picks the text, feeds input to the session, keeps
/// the clock going, and records the result when a round ends.
///
/// Rounds are typed in the settings' active profile and recorded under it.
/// [library] holds the texts of its language; another language's are loaded
/// with [loadTexts] when the profile changes.
class PracticeController extends ChangeNotifier {
  PracticeController({
    required this._library,
    required this._settings,
    required HistoryStore historyStore,
    Future<TextLibrary> Function(Language)? loadTexts,
    Random? random,
    DateTime Function()? clock,
  }) : _historyStore = historyStore,
       _loadTexts = loadTexts ?? TextLibrary.load,
       _random = random ?? Random(),
       _clock = clock ?? DateTime.now,
       _history = historyStore.load(),
       _profile = _settings.value.profile.copyWith(
         language: _library.language,
       ) {
    _session = _newSession(_pickText());
    _settings.addListener(_onSettingsChanged);
  }

  TextLibrary _library;
  final SettingsStore _settings;
  final HistoryStore _historyStore;
  final Future<TextLibrary> Function(Language) _loadTexts;
  final Random _random;
  final DateTime Function() _clock;

  /// Every profile's results.
  History _history;

  /// What the current round was built from, to tell when settings outdate
  /// it. Its language is the library's, once that has loaded.
  Profile _profile;

  /// The language whose texts are being loaded, if any.
  Language? _loading;
  bool _disposed = false;

  late TypingSession _session;
  RoundOutcome? _outcome;
  Timer? _ticker;
  int _shownSecond = 0;

  /// The current round's mode.
  PracticeMode get mode => _profile.mode;
  TypingSession get session => _session;

  /// The active profile's results.
  History get history => _history.of(_settings.value.profile.id);

  /// Set once the current round has ended.
  RoundOutcome? get outcome => _outcome;

  DateTime now() => _clock();

  /// Switches mode, which starts a fresh round (via [_onSettingsChanged]).
  void selectMode(PracticeMode mode) => _settings.update(
    _settings.value.withProfile(_settings.value.profile.copyWith(mode: mode)),
  );

  /// A fresh text in the active profile, picking up any new mode, word list
  /// or language. A new language's round starts once its texts are loaded.
  void next() {
    final profile = _settings.value.profile;
    if (profile.language != _library.language) {
      unawaited(_load(profile.language));
      return;
    }
    _profile = profile;
    _restart(_pickText());
  }

  /// The same text again.
  void retry() => _restart(_session.text);

  KeystrokeOutcome input(String value) {
    final outcome = _session.input(value, now());
    if (_session.isFinished) {
      _complete();
    } else if (_session.isStarted) {
      _ticker ??= Timer.periodic(const Duration(milliseconds: 100), _onTick);
    }
    notifyListeners();
    return outcome;
  }

  /// Forgets the active profile's results.
  void clearHistory() {
    _history = _history.without(_settings.value.profile.id);
    _historyStore.save(_history);
    notifyListeners();
  }

  /// Removes profile [id] and its results; the last profile stays.
  void removeProfile(int id) {
    final settings = _settings.value;
    if (!settings.profiles.canRemove(id)) return;
    _history = _history.without(id);
    _historyStore.save(_history);
    _settings.update(settings.copyWith(profiles: settings.profiles.remove(id)));
    notifyListeners();
  }

  PracticeText _pickText() =>
      _library.textFor(_profile.mode, _profile.wordList, _random);

  TypingSession _newSession(PracticeText text) => TypingSession(
    text,
    timeLimit: switch (_profile.mode) {
      TimeMode(:final limit) => limit,
      WordsMode() || QuoteMode() => null,
    },
  );

  void _restart(PracticeText text) {
    _stopTicker();
    _outcome = null;
    _session = _newSession(text);
    notifyListeners();
  }

  Future<void> _load(Language language) async {
    if (_loading == language) return;
    _loading = language;
    final library = await _loadTexts(language);
    if (_loading == language) _loading = null;
    // The settings may have moved on, or the page closed, while loading.
    if (_disposed || language != _settings.value.profile.language) return;
    _library = library;
    // A round begun meanwhile is kept; it is in the old language.
    if (!_session.isStarted || _session.isFinished) next();
  }

  void _onSettingsChanged() {
    final profile = _settings.value.profile;
    final modeChanged = profile.mode != _profile.mode;
    // A new profile, word list or language replaces the text unless a round
    // is under way; quotes don't come from a word list.
    final untouched = !_session.isStarted || _session.isFinished;
    final profileChanged = profile.id != _profile.id && untouched;
    final listChanged =
        profile.wordList != _profile.wordList &&
        untouched &&
        profile.mode is! QuoteMode;
    final languageChanged = profile.language != _profile.language && untouched;
    if (!modeChanged && !profileChanged && !listChanged && !languageChanged) {
      return;
    }
    next();
  }

  void _onTick(Timer _) {
    if (_session.tick(now())) {
      _complete();
      notifyListeners();
      return;
    }
    // Live numbers change once a second; don't rebuild more often than that.
    final second = _session.elapsed(now()).inSeconds;
    if (second != _shownSecond) {
      _shownSecond = second;
      notifyListeners();
    }
  }

  void _complete() {
    _stopTicker();
    final at = now();
    final stats = _session.stats(at);
    final result = PracticeResult(
      profileId: _profile.id,
      modeKey: _profile.mode.key,
      language: _profile.language,
      wpm: stats.wpm,
      rawWpm: stats.rawWpm,
      accuracy: stats.accuracy,
      duration: stats.elapsed,
      finishedAt: at,
    );
    // Bests count within the profile: speeds on another setup don't compare.
    final past = _history.of(_profile.id);
    _outcome = RoundOutcome(
      result: result,
      stats: stats,
      isPersonalBest: past.isPersonalBest(result),
      previousBest: past.bestFor(_profile.language, _profile.mode.key)?.wpm,
      source: _session.text.source,
    );
    _history = _history.add(result);
    _historyStore.save(_history);
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
    _shownSecond = 0;
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    _settings.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
