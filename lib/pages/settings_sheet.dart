import 'package:flutter/material.dart';

import '../app_version.dart';
import '../models/language.dart';
import '../models/word_list.dart';
import '../practice/practice_controller.dart';
import '../settings/settings_store.dart';

Future<void> showSettingsSheet(
  BuildContext context,
  SettingsStore settings,
  PracticeController controller,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) =>
      _SettingsSheet(settings: settings, controller: controller),
);

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({required this.settings, required this.controller});

  final SettingsStore settings;
  final PracticeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ValueListenableBuilder(
      valueListenable: settings,
      builder: (context, value, _) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('settings', style: theme.textTheme.titleLarge),
              const SizedBox(height: 16),
              Text('theme', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('auto')),
                  ButtonSegment(value: ThemeMode.light, label: Text('light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('dark')),
                ],
                selected: {value.themeMode},
                onSelectionChanged: (s) =>
                    settings.update(value.copyWith(themeMode: s.first)),
              ),
              const SizedBox(height: 20),
              Text('profile', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final profile in value.profiles.all)
                    ChoiceChip(
                      label: Text(profile.name),
                      selected: profile.id == value.profile.id,
                      onSelected: (_) => settings.update(
                        value.copyWith(
                          profiles: value.profiles.select(profile.id),
                        ),
                      ),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add),
                    label: const Text('new'),
                    onPressed: () => _create(context),
                  ),
                ],
              ),
              Row(
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('rename'),
                    onPressed: () => _rename(context),
                  ),
                  if (value.profiles.canRemove(value.profile.id))
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('remove'),
                      onPressed: () => _remove(context),
                    ),
                ],
              ),
              Text(
                'Each profile keeps its own language, words, mode and '
                'progress.',
                style: muted,
              ),
              const SizedBox(height: 20),
              Text('language', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final language in Language.values)
                    ChoiceChip(
                      label: Text(language.label),
                      selected: language == value.profile.language,
                      onSelected: (_) => settings.update(
                        value.withProfile(
                          value.profile.copyWith(language: language),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text('words from', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<WordList>(
                segments: [
                  for (final list in WordList.values)
                    ButtonSegment(
                      value: list,
                      label: Text(list.label),
                      enabled: value.profile.language.wordLists.contains(list),
                    ),
                ],
                selected: {value.profile.words},
                onSelectionChanged: (s) => settings.update(
                  value.withProfile(value.profile.copyWith(wordList: s.first)),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('live wpm'),
                subtitle: const Text('show speed while typing'),
                value: value.liveWpm,
                onChanged: (on) => settings.update(value.copyWith(liveWpm: on)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('vibrate on mistakes'),
                subtitle: const Text('a light tap on a wrong key'),
                value: value.haptics,
                onChanged: (on) => settings.update(value.copyWith(haptics: on)),
              ),
              const SizedBox(height: 12),
              Text(
                'Words and quotes come from Monkeytype '
                '(github.com/monkeytypegame/monkeytype), under its own license.',
                style: muted,
              ),
              const SizedBox(height: 4),
              Text('Version $appVersionLabel', style: muted),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(title: 'new profile', initial: ''),
    );
    if (name == null) return;
    final value = settings.value;
    settings.update(value.copyWith(profiles: value.profiles.create(name)));
  }

  Future<void> _rename(BuildContext context) async {
    final profile = settings.value.profile;
    final name = await showDialog<String>(
      context: context,
      builder: (_) =>
          _NameDialog(title: 'rename profile', initial: profile.name),
    );
    if (name == null) return;
    settings.update(settings.value.withProfile(profile.renamed(name)));
  }

  Future<void> _remove(BuildContext context) async {
    final profile = settings.value.profile;
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('remove ${profile.name}?'),
        content: const Text(
          'Its results and personal bests will be gone with it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('remove'),
          ),
        ],
      ),
    );
    if (remove ?? false) controller.removeProfile(profile.id);
  }
}

/// Asks for a profile name; pops it, or nothing when cancelled or blank.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    Navigator.pop(context, name.isEmpty ? null : name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('profileName'),
      controller: _name,
      autofocus: true,
      decoration: const InputDecoration(hintText: 'e.g. phone, keyboard'),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('save')),
    ],
  );
}
