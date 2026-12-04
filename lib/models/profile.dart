import 'language.dart';
import 'practice_mode.dart';
import 'word_list.dart';

/// One practice setup: a name, a language and what is practised in it. A
/// language can have several, e.g. one for the phone and one for a keyboard;
/// each keeps its own history.
class Profile {
  const Profile({
    required this.id,
    required this.name,
    this.language = Language.english,
    this.wordList = WordList.common200,
    this.mode = PracticeMode.fallback,
  });

  /// Reads what [toJson] wrote; unknown values fall back to the defaults.
  factory Profile.fromJson(Map<String, Object?> json) {
    const defaults = Profile(id: 0, name: '');
    return Profile(
      id: json['id'] as int,
      name: json['name'] as String,
      language: Language.values.asNameMap()[json['lang']] ?? defaults.language,
      wordList: WordList.values.asNameMap()[json['list']] ?? defaults.wordList,
      mode: PracticeMode.parse(json['mode'] as String? ?? ''),
    );
  }

  /// Stable id that results are recorded under.
  final int id;
  final String name;
  final Language language;

  /// The list picked; a language without it uses [words] instead.
  final WordList wordList;

  /// The list words are actually drawn from in [language].
  WordList get words => language.listFor(wordList);

  /// The last mode picked.
  final PracticeMode mode;

  /// Renamed to [name], trimmed; a blank name keeps the current one.
  Profile renamed(String name) =>
      name.trim().isEmpty ? this : copyWith(name: name.trim());

  Profile copyWith({
    String? name,
    Language? language,
    WordList? wordList,
    PracticeMode? mode,
  }) => Profile(
    id: id,
    name: name ?? this.name,
    language: language ?? this.language,
    wordList: wordList ?? this.wordList,
    mode: mode ?? this.mode,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'lang': language.name,
    'list': wordList.name,
    'mode': mode.key,
  };
}
