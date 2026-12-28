import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engines/engine.dart';
import '../epub/epub_book.dart';
import '../playback/audio_handler.dart';
import '../reading/reading_controller.dart';

const _positionKey = 'position';

Future<EpubBook> _parseInBackground(Uint8List bytes) =>
    Isolate.run(() => parseEpub(bytes));

/// One screen: open a book, set up the engines once, tap a paragraph to start.
class HomePage extends StatefulWidget {
  final ReadingController controller;
  final ReadingAudioHandler handler;
  final List<Engine> engines;
  final File bookFile;
  final SharedPreferences preferences;
  const HomePage({
    super.key,
    required this.controller,
    required this.handler,
    required this.engines,
    required this.bookFile,
    required this.preferences,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  EpubBook? _book;
  int _chapter = 0;
  int _position = 0;
  List<Engine> _missing = const [];
  String? _setupStatus;
  bool _busy = true;
  final _currentTile = GlobalKey();

  ReadingController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onReading);
    _load();
  }

  @override
  void dispose() {
    _controller.removeListener(_onReading);
    super.dispose();
  }

  Future<void> _load() async {
    // Apart, so a broken engine never hides the saved book.
    try {
      await _checkEngines();
    } catch (e) {
      _say('$e');
    }
    try {
      if (await widget.bookFile.exists()) {
        final book = await _parseInBackground(
          await widget.bookFile.readAsBytes(),
        );
        _show(book, widget.preferences.getInt(_positionKey) ?? 0);
      }
    } catch (e) {
      _say('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkEngines() async {
    final missing = [
      for (final engine in widget.engines)
        if (!await engine.isReady()) engine,
    ];
    if (mounted) setState(() => _missing = missing);
  }

  void _show(EpubBook book, int position) {
    _controller.paragraphs = book.paragraphs;
    widget.handler.bookTitle = book.title;
    setState(() {
      _book = book;
      _position = position.clamp(0, book.paragraphs.length - 1);
      _chapter = book.chapterOf(_position);
    });
  }

  void _onReading() {
    final book = _book;
    if (book == null) return;
    final state = _controller.state;
    if (state != ReadingState.idle && _controller.index != _position) {
      _position = _controller.index;
      _chapter = book.chapterOf(_position);
      widget.preferences.setInt(_positionKey, _position);
    }
    setState(() {});
    if (state == ReadingState.playing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _followReading());
    }
  }

  /// Scrolls along with the reading, as long as the paragraph is nearby.
  void _followReading() {
    final current = _currentTile.currentContext;
    if (current != null) {
      Scrollable.ensureVisible(
        current,
        alignment: 0.3,
        duration: const Duration(milliseconds: 300),
      );
    }
  }

  Future<void> _open() async {
    // Not every Android file provider knows the EPUB type, so no filter.
    final file = await FilePicker.pickFile();
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await file.readAsBytes();
      final book = await _parseInBackground(bytes);
      await _controller.stop();
      await widget.bookFile.writeAsBytes(bytes);
      await widget.preferences.setInt(_positionKey, 0);
      _show(book, 0);
    } catch (e) {
      _say('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setUp() async {
    try {
      for (final engine in _missing) {
        setState(() => _setupStatus = 'Setting up ${engine.label}…');
        await engine.prepare(
          onStatus: (status) {
            if (mounted) setState(() => _setupStatus = status);
          },
        );
      }
    } catch (e) {
      _say('$e');
    } finally {
      if (mounted) setState(() => _setupStatus = null);
      await _checkEngines();
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _start(int paragraph) {
    final book = _book;
    if (book == null || paragraph < 0 || paragraph >= book.paragraphs.length) {
      return;
    }
    if (_missing.isNotEmpty) {
      _say('Download the translation model and voice first.');
      return;
    }
    setState(() {
      _position = paragraph;
      _chapter = book.chapterOf(paragraph);
    });
    widget.preferences.setInt(_positionKey, paragraph);
    _controller.playFrom(paragraph);
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    return Scaffold(
      appBar: AppBar(
        title: Text(book?.title ?? 'BolKitab'),
        actions: [
          IconButton(
            tooltip: 'Open EPUB',
            icon: const Icon(Icons.folder_open),
            onPressed: _busy ? null : _open,
          ),
        ],
      ),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_missing.isNotEmpty) _setupCard(),
                Expanded(
                  child: book == null
                      ? Center(
                          child: FilledButton(
                            onPressed: _open,
                            child: const Text('Open an EPUB'),
                          ),
                        )
                      : _paragraphs(book),
                ),
              ],
            ),
      bottomNavigationBar: book == null || _busy ? null : _controls(),
    );
  }

  Widget _setupCard() => Card(
    margin: const EdgeInsets.all(12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('One-time download, to read without internet:'),
          for (final engine in _missing) Text('• ${engine.setupNote}'),
          const SizedBox(height: 12),
          if (_setupStatus == null)
            FilledButton(onPressed: _setUp, child: const Text('Download'))
          else ...[
            Text(_setupStatus!),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    ),
  );

  Widget _paragraphs(EpubBook book) {
    final chapter = book.chapters[_chapter];
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButton<int>(
            isExpanded: true,
            value: _chapter,
            items: [
              for (var i = 0; i < book.chapters.length; i++)
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    book.chapters[i].title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (i) => setState(() => _chapter = i!),
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: ValueKey(_chapter),
            itemCount: chapter.length,
            itemBuilder: (context, i) {
              final index = chapter.start + i;
              final current = index == _position;
              final hindi = current && _controller.state != ReadingState.idle
                  ? _controller.hindi
                  : null;
              return ListTile(
                key: current ? _currentTile : null,
                selected: current,
                selectedTileColor: theme.colorScheme.secondaryContainer,
                title: Text(book.paragraphs[index]),
                subtitle: hindi == null ? null : Text(hindi),
                onTap: () => _start(index),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    final state = _controller.state;
    final playing =
        state == ReadingState.playing || state == ReadingState.preparing;
    return BottomAppBar(
      height: 120,
      child: Column(
        children: [
          Text(
            switch (state) {
              ReadingState.preparing => 'Translating…',
              ReadingState.error => _controller.error ?? 'Something went wrong',
              _ => 'Tap a paragraph to start there',
            },
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: 'Previous paragraph',
                icon: const Icon(Icons.skip_previous),
                onPressed: () => _start(_position - 1),
              ),
              IconButton.filled(
                tooltip: playing ? 'Pause' : 'Play',
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                onPressed: () {
                  if (playing) {
                    _controller.pause();
                  } else if (state == ReadingState.paused) {
                    _controller.resume();
                  } else {
                    _start(_position);
                  }
                },
              ),
              IconButton(
                tooltip: 'Next paragraph',
                icon: const Icon(Icons.skip_next),
                onPressed: () => _start(_position + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
