import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keyflow/models/language.dart';
import 'package:keyflow/models/practice_mode.dart';
import 'package:keyflow/models/profile.dart';
import 'package:keyflow/models/profiles.dart';
import 'package:keyflow/models/word_list.dart';
import 'package:keyflow/settings/settings_store.dart';

void main() {
  const english = Profile(id: 0, name: 'english');

  test('there is always an active profile', () {
    final none = Profiles(const []);
    expect(none.all, hasLength(1));
    expect(none.active, same(none.all.single));
    expect(Profiles([english], activeId: 7).active.id, 0);
  });

  test('a new profile copies the active one and becomes active', () {
    final profiles = Profiles([
      english.copyWith(language: Language.german, mode: const TimeMode(15)),
    ]).create('  laptop ');
    expect(profiles.all, hasLength(2));
    expect(profiles.active.id, 1);
    expect(profiles.active.name, 'laptop');
    expect(profiles.active.language, Language.german);
    expect(profiles.active.mode, const TimeMode(15));
    expect(profiles.create('').active.name, 'laptop', reason: 'blank name');
    expect(profiles.create('x').active.id, 2);
  });

  test('the last profile cannot be removed', () {
    final one = Profiles([english]);
    expect(one.canRemove(0), isFalse);
    expect(one.remove(0).all, hasLength(1));

    final two = one.create('phone');
    expect(two.active.id, 1);
    final left = two.remove(1);
    expect(left.all.single.id, 0);
    expect(left.active.id, 0, reason: 'removing the active picks another');
    expect(two.select(0).remove(1).active.id, 0);
  });

  test('editing a profile keeps which one is active', () {
    final profiles = Profiles([english]).create('phone');
    final edited = profiles.edit(english.renamed('desk'));
    expect(edited.all.first.name, 'desk');
    expect(edited.active.id, 1);
  });

  test('profiles are saved and restored', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);
    final value = store.value;
    store.update(
      value.copyWith(
        profiles: value.profiles
            .create('phone')
            .edit(
              Profile(
                id: 1,
                name: 'phone',
                language: Language.polish,
                mode: const QuoteMode(QuoteLength.long),
              ),
            ),
      ),
    );

    final restored = SettingsStore(prefs).value;
    expect(restored.profiles.all.map((p) => p.name), ['english', 'phone']);
    expect(restored.profile.id, 1);
    expect(restored.profile.language, Language.polish);
    expect(restored.profile.mode, const QuoteMode(QuoteLength.long));
  });

  test('settings from before profiles become the first profile', () async {
    SharedPreferences.setMockInitialValues({
      'language': 'german',
      'wordList': 'common1k',
      'mode': 'time:15',
    });
    final prefs = await SharedPreferences.getInstance();
    final profile = SettingsStore(prefs).value.profile;
    expect(profile.id, 0);
    expect(profile.name, 'deutsch');
    expect(profile.language, Language.german);
    expect(profile.wordList, WordList.common1k);
    expect(profile.mode, const TimeMode(15));
  });
}
