import 'package:flutter/material.dart';

import '../reading/book_context.dart';

/// The people learnt about in this book, for the reader to correct.
class PeoplePage extends StatefulWidget {
  final BookContext book;
  const PeoplePage({super.key, required this.book});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  bool _changed = false;

  Future<void> _edit(Character character) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => _PersonDialog(character: character),
    );
    if (changed != true) return;
    await widget.book.save();
    if (mounted) setState(() => _changed = true);
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.book.characters;
    return PopScope(
      canPop: false,
      // Tells the reader screen whether anything was corrected.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('People in this book')),
        body: people.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Nobody yet. People are added as you listen with a '
                  'translator that uses context.',
                  textAlign: TextAlign.center,
                ),
              )
            : ListView(
                children: [
                  for (final person in people)
                    ListTile(
                      title: Text(person.name),
                      subtitle: Text(
                        [
                          if (person.hindi.isNotEmpty) person.hindi,
                          genderLabel(person.gender),
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _edit(person),
                    ),
                ],
              ),
      ),
    );
  }
}

String genderLabel(Gender gender) => switch (gender) {
  Gender.woman => 'Woman',
  Gender.man => 'Man',
  Gender.unknown => 'Not known',
};

class _PersonDialog extends StatefulWidget {
  final Character character;
  const _PersonDialog({required this.character});

  @override
  State<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends State<_PersonDialog> {
  late final _hindi = TextEditingController(text: widget.character.hindi);
  late Gender _gender = widget.character.gender;

  @override
  void dispose() {
    _hindi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.character.name),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _hindi,
          decoration: const InputDecoration(labelText: 'Name in Hindi'),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final gender in Gender.values)
              ChoiceChip(
                label: Text(genderLabel(gender)),
                selected: _gender == gender,
                onSelected: (_) => setState(() => _gender = gender),
              ),
          ],
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () {
          widget.character.removed = true;
          Navigator.pop(context, true);
        },
        child: const Text('Remove'),
      ),
      FilledButton(
        onPressed: () {
          widget.character
            ..hindi = _hindi.text.trim()
            ..gender = _gender
            ..edited = true;
          Navigator.pop(context, true);
        },
        child: const Text('Save'),
      ),
    ],
  );
}
