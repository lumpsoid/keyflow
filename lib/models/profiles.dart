import 'profile.dart';

/// Every profile and the one being practised in. There is always at least
/// one, and the active one is always among them.
class Profiles {
  /// [all] in order; [activeId] picks the active one, else the first is.
  factory Profiles(Iterable<Profile> all, {int? activeId}) {
    final list = List<Profile>.unmodifiable(all.isEmpty ? [_first] : all);
    return Profiles._(
      list,
      list.firstWhere((p) => p.id == activeId, orElse: () => list.first),
    );
  }

  Profiles._(this.all, this.active);

  static const _first = Profile(id: 0, name: 'english');

  final List<Profile> all;
  final Profile active;

  /// Whether [id] may be removed: the last profile stays.
  bool canRemove(int id) => all.length > 1 && all.any((p) => p.id == id);

  Profiles select(int id) => Profiles(all, activeId: id);

  /// Adds a profile named [name] that starts as a copy of the active one,
  /// and makes it active.
  Profiles create(String name) {
    final id = all.fold(0, (max, p) => p.id > max ? p.id : max) + 1;
    final created = Profile(
      id: id,
      name: active.name,
      language: active.language,
      wordList: active.wordList,
      mode: active.mode,
    ).renamed(name);
    return Profiles([...all, created], activeId: id);
  }

  /// Replaces the profile with [profile]'s id.
  Profiles edit(Profile profile) => Profiles([
    for (final p in all) p.id == profile.id ? profile : p,
  ], activeId: active.id);

  /// Drops profile [id], unless it is the last one. Removing the active
  /// one makes the first remaining active.
  Profiles remove(int id) => canRemove(id)
      ? Profiles(all.where((p) => p.id != id), activeId: active.id)
      : this;
}
