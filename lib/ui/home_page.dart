import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../engines/engine.dart';
import '../epub/epub_book.dart';
import '../playback/audio_handler.dart';
import '../reading/book_context.dart';
import '../reading/reading_controller.dart';
import 'paragraph_tile.dart';
import 'people_page.dart';
import 'key_dialog.dart';
import 'player_bar.dart';
import 'settings_sheet.dart';
import 'setup_view.dart';

const _positionKey = 'position';
const _translatorKey = 'translator';
const _voiceKey = 'voice';
const _speedKey = 'speed';
const _textSizeKey = 'textSize';

Future<EpubBook> _parseInBackground(Uint8List bytes) =>
    Isolate.run(() => parseEpub(bytes));

/// Sets up the engines once, then reads a book from any paragraph.
class HomePage extends StatefulWidget {
  final ReadingController controller;
  final ReadingAudioHandler handler;
  final List<Engine> engines;
  final File bookFile;
  final SharedPreferences preferences;

  /// The translators this phone can run, the default first. With fewer than
  /// two there is nothing to choose.
  final List<TranslationEngine> translators;

  /// The voices to choose from, the default first.
  final List<VoiceEngine> voices;
  const HomePage({
    super.key,
    required this.controller,
    required this.handler,
    required this.engines,
    required this.bookFile,
    required this.preferences,
    this.translators = const [],
    this.voices = const [],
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
  double? _setupProgress;
  String? _setupError;
  bool _busy = true;
  final _currentTile = GlobalKey();

  ReadingController get _controller => widget.controller;

  /// [HomePage.engines] with the chosen translator and voice in their places.
  List<Engine> get _engines => [
    for (final engine in widget.engines)
      switch (engine) {
        TranslationEngine() => _controller.preparer.translator,
        VoiceEngine() => _controller.preparer.voice,
        _ => engine,
      },
  ];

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
    final saved = widget.preferences.getString(_translatorKey);
    for (final translator in widget.translators) {
      // A removed key falls back to the default translator.
      if (translator.id == saved &&
          (translator is! KeyedTranslator || translator.apiKey.isNotEmpty)) {
        _controller.preparer.translator = translator;
      }
    }
    final voice = widget.preferences.getString(_voiceKey);
    for (final candidate in widget.voices) {
      if (candidate.id == voice) _controller.preparer.voice = candidate;
    }
    unawaited(_controller.output.setSpeed(_speed));
    // Apart, so a broken engine never hides the saved book.
    try {
      await _checkEngines();
    } catch (e) {
      debugPrint('Engine check failed: $e');
      _say('Something is wrong with the reading setup. Try reinstalling.');
    }
    try {
      if (await widget.bookFile.exists()) {
        final book = await _parseInBackground(
          await widget.bookFile.readAsBytes(),
        );
        await _openPeople(book);
        _show(book, widget.preferences.getInt(_positionKey) ?? book.start);
      }
    } catch (e) {
      debugPrint('Opening the saved book failed: $e');
      _say('Couldn’t open the last book.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkEngines() async {
    final missing = [
      for (final engine in _engines)
        if (!await engine.isReady()) engine,
    ];
    if (mounted) setState(() => _missing = missing);
  }

  Future<void> _openPeople(EpubBook book) async {
    _controller.preparer.book = await BookContext.open(
      Directory(p.join(widget.bookFile.parent.path, 'people')),
      book.paragraphs,
    );
  }

  Future<void> _showPeople() async {
    final people = _controller.preparer.book;
    if (people == null) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => PeoplePage(book: people)),
    );
    // What was already prepared used the old details.
    if (changed == true && mounted) await _controller.stop();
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
    if (state == ReadingState.error) {
      debugPrint('Reading failed: ${_controller.error}');
      final cause = _controller.cause;
      if (cause is EngineException) _say(cause.message);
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
        alignment: 0.2,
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
      await widget.preferences.setInt(_positionKey, book.start);
      await _openPeople(book);
      _show(book, book.start);
    } on EpubException catch (e) {
      debugPrint('$e');
      _say(e.message);
    } catch (e) {
      debugPrint('Opening failed: $e');
      _say('Couldn’t open that file.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setUp() async {
    setState(() => _setupError = null);
    try {
      for (final engine in _missing) {
        setState(() {
          _setupStatus = 'Downloading…';
          _setupProgress = null;
        });
        await engine.prepare(
          onStatus: (status, progress) {
            if (!mounted) return;
            setState(() {
              _setupStatus = status;
              _setupProgress = progress;
            });
          },
        );
      }
      await _checkEngines();
    } catch (e) {
      debugPrint('Setup failed: $e');
      if (mounted) {
        setState(
          () => _setupError = e is EngineException
              ? e.message
              : 'The download didn’t finish. Check your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _setupStatus = null);
    }
  }

  Future<void> _use(TranslationEngine translator) async {
    final previous = _controller.preparer.translator;
    if (translator is KeyedTranslator && translator.apiKey.isEmpty) {
      if (!await _editKey(translator) || translator.apiKey.isEmpty) return;
    }
    if (translator == previous) return;
    setState(() => _busy = true);
    try {
      await _controller.stop();
      // The paragraph in hand still needs the old model.
      await _controller.preparer.idle;
      await previous.dispose();
      _controller.preparer.translator = translator;
      _setupError = null;
      await widget.preferences.setString(_translatorKey, translator.id);
      await _checkEngines();
    } catch (e) {
      debugPrint('Switching translator failed: $e');
      _say('Couldn’t switch the translator.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useVoice(VoiceEngine voice) async {
    final previous = _controller.preparer.voice;
    if (voice == previous) return;
    setState(() => _busy = true);
    try {
      await _controller.stop();
      await _controller.preparer.idle;
      await previous.dispose();
      _controller.preparer.voice = voice;
      _setupError = null;
      await widget.preferences.setString(_voiceKey, voice.id);
      await _checkEngines();
    } catch (e) {
      debugPrint('Switching voice failed: $e');
      _say('Couldn’t switch the voice.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns whether something was saved.
  Future<bool> _editKey(KeyedTranslator translator) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => KeyDialog(translator: translator),
    );
    if (saved != true || !mounted) return false;
    final preparer = _controller.preparer;
    if (preparer.translator == translator && translator.apiKey.isEmpty) {
      await _use(widget.translators.first);
    }
    return true;
  }

  double get _speed => widget.preferences.getDouble(_speedKey) ?? 1;

  double get _textSize => widget.preferences.getDouble(_textSizeKey) ?? 1;

  Future<void> _openSettings() async {
    final picked = await showModalBottomSheet<Engine>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SettingsSheet(
        speed: _speed,
        textSize: _textSize,
        onSpeed: (speed) {
          widget.preferences.setDouble(_speedKey, speed);
          _controller.output.setSpeed(speed);
        },
        onTextSize: (size) {
          widget.preferences.setDouble(_textSizeKey, size);
          setState(() {});
        },
        voices: widget.voices,
        translators: widget.translators,
        voice: _controller.preparer.voice,
        translator: _controller.preparer.translator,
        onEditKey: _editKey,
        took: _controller.preparer.lastTranslationTime,
      ),
    );
    if (!mounted) return;
    if (picked is TranslationEngine) await _use(picked);
    if (picked is VoiceEngine) await _useVoice(picked);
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
    setState(() {
      _position = paragraph;
      _chapter = book.chapterOf(paragraph);
    });
    widget.preferences.setInt(_positionKey, paragraph);
    _controller.playFrom(paragraph);
  }

  void _playPause() {
    switch (_controller.state) {
      case ReadingState.playing || ReadingState.preparing:
        _controller.pause();
      case ReadingState.paused:
        _controller.resume();
      case ReadingState.idle || ReadingState.error:
        _start(_position);
    }
  }

  Future<void> _pickChapter(EpubBook book) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context);
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (var i = 0; i < book.chapters.length; i++)
                ListTile(
                  selected: i == _chapter,
                  title: Text(
                    book.chapters[i].title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: i == _chapter
                      ? Icon(Icons.check, color: theme.colorScheme.primary)
                      : null,
                  onTap: () => Navigator.pop(context, i),
                ),
            ],
          ),
        );
      },
    );
    if (picked != null && mounted) setState(() => _chapter = picked);
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    if (_busy) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_missing.isNotEmpty) {
      return Scaffold(
        body: SetupView(
          missing: _missing,
          status: _setupStatus,
          progress: _setupProgress,
          error: _setupError,
          onDownload: _setUp,
          alternatives: {
            if (widget.translators.isNotEmpty &&
                _controller.preparer.translator != widget.translators.first)
              'Use Google ML Kit instead': () => _use(widget.translators.first),
            for (final voice in widget.voices)
              if (voice != _controller.preparer.voice &&
                  _missing.contains(_controller.preparer.voice))
                'Use ${voice.label} instead': () => _useVoice(voice),
          },
        ),
      );
    }
    if (book == null) return Scaffold(body: _empty());
    final chapter = book.chapters[_chapter];
    // The chapter on screen can differ from the one being read.
    final here = _position - chapter.start;
    return Scaffold(
      appBar: AppBar(
        title: _title(book),
        actions: [
          IconButton(
            tooltip: 'Listening settings',
            icon: const Icon(Icons.tune),
            onPressed: _openSettings,
          ),
          if (_controller.preparer.translator is ContextualTranslator)
            IconButton(
              tooltip: 'People in this book',
              icon: const Icon(Icons.people_outline),
              onPressed: _showPeople,
            ),
          IconButton(
            tooltip: 'Open another book',
            icon: const Icon(Icons.folder_open_outlined),
            onPressed: _open,
          ),
        ],
      ),
      body: MediaQuery(
        // The reader's choice on top of the phone's own text size.
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            MediaQuery.textScalerOf(context).scale(1) * _textSize,
          ),
        ),
        child: ListView.builder(
          key: ValueKey(_chapter),
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: chapter.length,
          itemBuilder: (context, i) {
            final index = chapter.start + i;
            final current = index == _position;
            return ParagraphTile(
              key: current ? _currentTile : null,
              english: book.paragraphs[index],
              hindi: current && _controller.state != ReadingState.idle
                  ? _controller.hindi
                  : null,
              current: current,
              onTap: () => _start(index),
            );
          },
        ),
      ),
      bottomNavigationBar: PlayerBar(
        state: _controller.state,
        paragraph: here >= 0 && here < chapter.length ? here : 0,
        length: chapter.length,
        onPrevious: () => _start(_position - 1),
        onPlayPause: _playPause,
        onNext: () => _start(_position + 1),
      ),
    );
  }

  Widget _title(EpubBook book) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: () => _pickChapter(book),
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  book.chapters[_chapter].title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
              Icon(Icons.expand_more, size: 18, color: muted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _empty() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'No book yet',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose an English EPUB without DRM. It stays on this phone.',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _open,
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Open an EPUB'),
            ),
          ],
        ),
      ),
    );
  }
}
