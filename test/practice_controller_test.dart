import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keyflow/history/history_store.dart';
import 'package:keyflow/models/language.dart';
import 'package:keyflow/models/practice_mode.dart';
import 'package:keyflow/models/profile.dart';
import 'package:keyflow/models/word_list.dart';
import 'package:keyflow/practice/practice_controller.dart';
import 'package:keyflow/settings/settings_store.dart';

import 'fakes.dart';

void main() {
  late SharedPreferences prefs;
  late SettingsStore settings;
  late DateTime now;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'mode': 'words:10'});
    prefs = await SharedPreferences.getInstance();
    settings = SettingsStore(prefs);
    now = DateTime(2026, 5, 1, 8);
  });

  PracticeController controller() => PracticeController(
    library: fakeLibrary(),
    settings: settings,
    historyStore: HistoryStore(prefs),
    loadTexts: (language) async => fakeLibraryIn(language),
    clock: () => now,
  );

  /// Changes the active profile, as the settings sheet does.
  void edit(Profile Function(Profile) change) => settings.update(
    settings.value.withProfile(change(settings.value.profile)),
  );

  void typeAll(PracticeController c) {
    final text = c.session.words.join(' ');
    for (var i = 1; i <= text.length; i++) {
      now = now.add(const Duration(milliseconds: 150));
      c.input(text.substring(0, i));
    }
  }

  test('restores the last mode and records a finished round', () {
    final c = controller();
    expect(c.mode, const WordsMode(10));
    expect(c.session.words, List.filled(10, 'go'));

    typeAll(c);
    final outcome = c.outcome;
    expect(outcome, isNotNull);
    expect(outcome!.result.modeKey, 'words:10');
    expect(outcome.result.accuracy, 100);
    expect(outcome.previousBest, isNull);
    expect(HistoryStore(prefs).load().results, hasLength(1));
    c.dispose();
  });

  test('a faster second round is a personal best', () {
    final c = controller();
    typeAll(c);
    c.next();
    final text = c.session.words.join(' ');
    c.input(text[0]);
    now = now.add(const Duration(milliseconds: 500));
    c.input(text);
    expect(c.outcome!.isPersonalBest, isTrue);
    c.dispose();
  });

  test('changing mode starts a fresh round and is remembered', () {
    final c = controller();
    c.selectMode(const QuoteMode(QuoteLength.short));
    expect(c.mode, const QuoteMode(QuoteLength.short));
    expect(c.session.text.source, 'Hamlet');
    expect(
      SettingsStore(prefs).value.profile.mode,
      const QuoteMode(QuoteLength.short),
    );
    c.dispose();
  });

  test('a new word list replaces an untouched round only', () {
    final c = controller();
    edit((p) => p.copyWith(wordList: WordList.common1k));
    expect(c.session.words.first, 'run');

    c.input('r');
    edit((p) => p.copyWith(wordList: WordList.common200));
    expect(c.session.words.first, 'run', reason: 'round in progress is kept');
    c.next();
    expect(c.session.words.first, 'go');
    c.dispose();
  });

  test('a new language replaces an untouched round once loaded', () async {
    final c = controller();
    edit((p) => p.copyWith(language: Language.german));
    await pumpEventQueue();
    expect(c.session.words.first, 'german200');

    typeAll(c);
    expect(c.outcome!.result.language, Language.german);
    expect(HistoryStore(prefs).load().results.single.language, Language.german);
    c.dispose();
  });

  test('a round in progress keeps its language', () async {
    final c = controller();
    c.input('g');
    edit((p) => p.copyWith(language: Language.russian));
    await pumpEventQueue();
    expect(c.session.words.first, 'go');

    typeAll(c);
    expect(c.outcome!.result.language, Language.english);
    c.next();
    await pumpEventQueue();
    expect(c.session.words.first, 'russian200');
    c.dispose();
  });

  test('a language without the 1k list uses its 200', () async {
    final c = controller();
    edit(
      (p) => p.copyWith(language: Language.polish, wordList: WordList.common1k),
    );
    await pumpEventQueue();
    expect(settings.value.profile.words, WordList.common200);
    expect(c.session.words.first, 'polish200');
    c.dispose();
  });

  test('each profile keeps its own progress', () {
    final c = controller();
    typeAll(c);
    expect(c.outcome!.result.profileId, 0);

    final value = settings.value;
    settings.update(value.copyWith(profiles: value.profiles.create('laptop')));
    expect(c.outcome, isNull, reason: 'a new profile starts a round');
    expect(c.history.isEmpty, isTrue);
    typeAll(c);
    expect(c.outcome!.result.profileId, 1);
    expect(c.outcome!.previousBest, isNull, reason: 'nothing to beat here');
    expect(c.history.results, hasLength(1));

    c.clearHistory();
    expect(c.history.isEmpty, isTrue);
    settings.update(
      settings.value.copyWith(profiles: settings.value.profiles.select(0)),
    );
    expect(c.history.results, hasLength(1), reason: 'only one was cleared');
    c.dispose();
  });

  test('switching profile picks up its language and mode', () async {
    final c = controller();
    final value = settings.value;
    settings.update(value.copyWith(profiles: value.profiles.create('de')));
    edit(
      (p) => p.copyWith(language: Language.german, mode: const WordsMode(25)),
    );
    await pumpEventQueue();
    expect(c.mode, const WordsMode(25));
    expect(c.session.words.first, 'german200');

    settings.update(
      settings.value.copyWith(profiles: settings.value.profiles.select(0)),
    );
    await pumpEventQueue();
    expect(c.mode, const WordsMode(10));
    expect(c.session.words.first, 'go');
    c.dispose();
  });

  test('removing a profile removes its results', () {
    final c = controller();
    typeAll(c);
    final value = settings.value;
    settings.update(value.copyWith(profiles: value.profiles.create('laptop')));
    typeAll(c);
    expect(HistoryStore(prefs).load().results, hasLength(2));

    c.removeProfile(1);
    expect(settings.value.profiles.all.single.id, 0);
    expect(HistoryStore(prefs).load().results.single.profileId, 0);
    c.removeProfile(0);
    expect(settings.value.profiles.all, hasLength(1), reason: 'last stays');
    c.dispose();
  });
}
