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
import '../language.dart';
import '../pdf/pdf_book.dart';
import '../playback/audio_handler.dart';
import '../reading/book_context.dart';
import '../reading/paragraph_preparer.dart';
import '../reading/reading_controller.dart';
import 'paragraph_tile.dart';
import 'people_page.dart';
import 'key_dialog.dart';
import 'language_picker.dart';
import 'player_bar.dart';
import 'reading_tile.dart';
import 'settings_sheet.dart';
import 'setup_view.dart';

const _positionKey = 'position';
const _translatorKey = 'translator';
const _voiceKey = 'voice';
const _speedKey = 'speed';
const _textSizeKey = 'textSize';
const _languageKey = 'language';
const _bookLanguageKey = 'bookLanguage';
const _readOnlyKey = 'readOnly';

/// The file name of a PDF, which stands in for its title.
const _bookNameKey = 'bookName';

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

  /// The voices to choose from, the default first, when [voicesFor] is not
  /// given.
  final List<VoiceEngine> voices;

  /// The voices for a language, the default first.
  final Future<List<VoiceEngine>> Function(Language)? voicesFor;
  const HomePage({
    super.key,
    required this.controller,
    required this.handler,
    required this.engines,
    required this.bookFile,
    required this.preferences,
    this.translators = const [],
    this.voices = const [],
    this.voicesFor,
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
  ParagraphPreparer get _preparer => _controller.preparer;

  late List<VoiceEngine> _voices = widget.voices;

  /// Where the list on screen opens, so it can start at the reader's place.
  int _anchor = 0;

  /// The paragraphs built right now, when reading without a voice.
  final _onScreen = <int, BuildContext>{};

  /// Changes whenever saved translations on screen are out of date.
  int _generation = 0;
  bool _saidTranslationError = false;

  Language get _target =>
      languageByCode(widget.preferences.getString(_languageKey)) ?? hindi;

  /// The book's language; English until a book says otherwise.
  Language get _source {
    final book = _book;
    if (book == null) return english;
    return languageByCode(widget.preferences.getString(_bookLanguageKey)) ??
        _detected;
  }

  Language _detected = english;

  bool get _translating => _source.code != _target.code;
  bool get _readOnly => widget.preferences.getBool(_readOnlyKey) ?? false;

  /// What reading the open book the chosen way needs set up.
  List<Engine> get _engines => [
    if (_translating) _preparer.translator,
    if (!_readOnly) _preparer.voice,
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

  /// Which translator it is, whatever languages it is set to.
  String _family(TranslationEngine translator) =>
      translator.id.split(':').first;

  Future<void> _load() async {
    final saved = widget.preferences.getString(_translatorKey);
    for (final translator in widget.translators) {
      // A removed key falls back to the default translator.
      if (_family(translator) == saved &&
          (translator is! KeyedTranslator || translator.apiKey.isNotEmpty)) {
        _controller.preparer.translator = translator;
      }
    }
    unawaited(_controller.output.setSpeed(_speed));
    // The book first, as its language decides what is needed.
    try {
      if (await widget.bookFile.exists()) {
        final book = await _parse(
          await widget.bookFile.readAsBytes(),
          widget.preferences.getString(_bookNameKey) ?? 'Book',
        );
        _detected = detectLanguage(book.paragraphs, book.language);
        _show(book, widget.preferences.getInt(_positionKey) ?? book.start);
      }
    } catch (e) {
      debugPrint('Opening the saved book failed: $e');
      _say('Couldn’t open the last book.');
    }
    // Apart, so a broken engine never hides the saved book.
    try {
      await _applyLanguages();
    } catch (e) {
      debugPrint('Engine check failed: $e');
      _say('Something is wrong with the reading setup. Try reinstalling.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<EpubBook> _parse(Uint8List bytes, String name) => isPdf(bytes)
      ? parsePdf(
          bytes,
          name.replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), ''),
        )
      : _parseInBackground(bytes);

  /// Points the engines at the book's language and the one wanted.
  Future<void> _applyLanguages() async {
    for (final translator in [...widget.translators, _preparer.translator]) {
      translator.translateBetween(_source, _target);
    }
    _preparer
      ..translating = _translating
      ..language = _target;
    final voicesFor = widget.voicesFor;
    if (voicesFor != null) _voices = await voicesFor(_target);
    final saved = widget.preferences.getString(_voiceKey);
    final voice =
        _voices.where((v) => v.id == saved).firstOrNull ?? _voices.firstOrNull;
    if (voice != null) _preparer.voice = voice;
    final book = _book;
    if (book != null) await _openPeople(book);
    _generation++;
    _saidTranslationError = false;
    await _checkEngines();
  }

  /// Stops reading, changes something, and checks what that calls for.
  Future<void> _change(Future<void> Function() change) async {
    setState(() => _busy = true);
    try {
      await _controller.stop();
      // The paragraph in hand still needs the old settings.
      await _preparer.idle;
      _setupError = null;
      await change();
      await _applyLanguages();
    } catch (e) {
      debugPrint('Changing the setup failed: $e');
      _say('Couldn’t change that.');
    } finally {
      _anchorHere();
      if (mounted) setState(() => _busy = false);
    }
  }

  void _anchorHere() {
    final book = _book;
    if (book == null) return;
    final chapter = book.chapters[_chapter];
    _anchor = book.chapterOf(_position) == _chapter ? _position : chapter.start;
    _onScreen.clear();
  }

  Future<void> _setLanguage(Language language) =>
      _change(() => widget.preferences.setString(_languageKey, language.code));

  Future<void> _checkEngines() async {
    final missing = [
      for (final engine in _engines)
        if (!await engine.isReady()) engine,
    ];
    if (mounted) setState(() => _missing = missing);
  }

  Future<void> _openPeople(EpubBook book) async {
    _preparer.book = await BookContext.open(
      Directory(p.join(widget.bookFile.parent.path, 'people')),
      book.paragraphs,
      language: _target.code,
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
    if (changed == true && mounted) {
      await _controller.stop();
      setState(() => _generation++);
    }
  }

  void _show(EpubBook book, int position) {
    _controller.paragraphs = book.paragraphs;
    widget.handler.bookTitle = book.title;
    setState(() {
      _book = book;
      _position = position.clamp(0, book.paragraphs.length - 1);
      _chapter = book.chapterOf(_position);
      _anchorHere();
    });
  }

  void _onReading() {
    final book = _book;
    if (book == null) return;
    final state = _controller.state;
    if (state != ReadingState.idle && _controller.index != _position) {
      _position = _controller.index;
      final chapter = book.chapterOf(_position);
      if (chapter != _chapter) {
        _chapter = chapter;
        _anchorHere();
      }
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
      final book = await _parse(bytes, file.name);
      await _controller.stop();
      await _preparer.idle;
      await widget.bookFile.writeAsBytes(bytes);
      await widget.preferences.setString(_bookNameKey, file.name);
      await widget.preferences.setInt(_positionKey, book.start);
      // What was said about the last book's language says nothing of this one.
      await widget.preferences.remove(_bookLanguageKey);
      _detected = detectLanguage(book.paragraphs, book.language);
      _show(book, book.start);
      await _applyLanguages();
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
    final previous = _preparer.translator;
    if (translator is KeyedTranslator && translator.apiKey.isEmpty) {
      if (!await _editKey(translator) || translator.apiKey.isEmpty) return;
    }
    if (translator == previous) return;
    await _change(() async {
      await previous.dispose();
      _preparer.translator = translator;
      await widget.preferences.setString(_translatorKey, _family(translator));
    });
  }

  Future<void> _useVoice(VoiceEngine voice) async {
    final previous = _preparer.voice;
    if (voice == previous) return;
    await _change(() async {
      await previous.dispose();
      await widget.preferences.setString(_voiceKey, voice.id);
    });
  }

  Future<void> _setReadOnly(bool readOnly) =>
      _change(() => widget.preferences.setBool(_readOnlyKey, readOnly));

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
    final picked = await showModalBottomSheet<Object>(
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
        voices: _voices,
        translators: widget.translators,
        voice: _preparer.voice,
        translator: _preparer.translator,
        onEditKey: _editKey,
        bookLanguage: _source,
        language: _target,
        readOnly: _readOnly,
        took: _preparer.lastTranslationTime,
      ),
    );
    if (!mounted) return;
    if (picked is TranslationEngine) await _use(picked);
    if (picked is VoiceEngine) await _useVoice(picked);
    if (picked is LanguageChoice) {
      if (picked.ofBook) {
        await _change(
          () => widget.preferences.setString(
            _bookLanguageKey,
            picked.language.code,
          ),
        );
      } else {
        await _setLanguage(picked.language);
      }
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

  void _showChapter(int chapter) {
    final book = _book!;
    setState(() {
      _chapter = chapter;
      // Reading on screen, being in a chapter is where you are.
      if (_readOnly) {
        _position = book.chapters[chapter].start;
        widget.preferences.setInt(_positionKey, _position);
      }
      _anchorHere();
    });
  }

  /// Notes the first paragraph in view once scrolling stops.
  bool _keepPlace(ScrollEndNotification notification) {
    final viewport = notification.context?.findRenderObject();
    if (viewport is! RenderBox) return false;
    final top = viewport.localToGlobal(Offset.zero).dy;
    for (final index in _onScreen.keys.toList()..sort()) {
      final box = _onScreen[index]?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy + box.size.height <= top + 8) {
        continue;
      }
      _position = index;
      widget.preferences.setInt(_positionKey, index);
      break;
    }
    return false;
  }

  Widget _paragraph(EpubBook book, int index) {
    final current = index == _position;
    if (!_readOnly) {
      return ParagraphTile(
        key: current ? _currentTile : null,
        original: book.paragraphs[index],
        translation:
            current && _translating && _controller.state != ReadingState.idle
            ? _controller.hindi
            : null,
        from: _source,
        to: _target,
        current: current,
        onTap: () => _start(index),
      );
    }
    return _Tracked(
      key: ValueKey((index, _generation)),
      index: index,
      onScreen: _onScreen,
      child: ReadingTile(
        original: book.paragraphs[index],
        from: _source,
        to: _target,
        translate: (wanted) => _preparer.translate(
          book.paragraphs[index],
          earlier: _controller.earlierThan(index),
          passage: _controller.passageAt(index),
          wanted: wanted,
        ),
        onError: (e) {
          debugPrint('Translating failed: $e');
          if (e is EngineException && !_saidTranslationError) {
            _saidTranslationError = true;
            _say(e.message);
          }
        },
      ),
    );
  }

  /// The chapter, opening at [_anchor] and scrolling both ways from it.
  Widget _chapterList(EpubBook book, Chapter chapter) {
    const center = ValueKey('anchor');
    final last = _chapter == book.chapters.length - 1;
    return NotificationListener<ScrollEndNotification>(
      onNotification: _readOnly ? _keepPlace : null,
      child: CustomScrollView(
        key: ValueKey((_chapter, _anchor, _readOnly)),
        center: center,
        slivers: [
          SliverList.builder(
            itemCount: _anchor - chapter.start,
            itemBuilder: (context, i) => _paragraph(book, _anchor - 1 - i),
          ),
          SliverPadding(
            key: center,
            padding: const EdgeInsets.symmetric(vertical: 8),
            sliver: SliverList.builder(
              itemCount: chapter.start + chapter.length - _anchor,
              itemBuilder: (context, i) => _paragraph(book, _anchor + i),
            ),
          ),
          if (_readOnly && !last)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: OutlinedButton(
                  onPressed: () => _showChapter(_chapter + 1),
                  child: const Text('Next chapter'),
                ),
              ),
            ),
        ],
      ),
    );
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
    if (picked != null && mounted) _showChapter(picked);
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
          language: _target,
          onLanguage: _setLanguage,
          alternatives: {
            if (!_readOnly && _missing.contains(_preparer.voice))
              'Read without a voice': () => _setReadOnly(true),
            if (widget.translators.isNotEmpty &&
                _missing.contains(_preparer.translator) &&
                _preparer.translator != widget.translators.first)
              'Use Google ML Kit instead': () => _use(widget.translators.first),
            for (final voice in _voices)
              if (voice != _preparer.voice &&
                  _missing.contains(_preparer.voice))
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
            tooltip: 'Settings',
            icon: const Icon(Icons.tune),
            onPressed: _openSettings,
          ),
          IconButton(
            tooltip: _readOnly ? 'Listen' : 'Read without a voice',
            icon: Icon(
              _readOnly ? Icons.headphones_outlined : Icons.menu_book_outlined,
            ),
            onPressed: () => _setReadOnly(!_readOnly),
          ),
          if (_translating && _preparer.translator is ContextualTranslator)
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
        child: _chapterList(book, chapter),
      ),
      bottomNavigationBar: _readOnly
          ? null
          : PlayerBar(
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
              'Choose an EPUB or PDF without DRM. It stays on this phone.',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            LanguagePicker(
              label: 'My language',
              value: _target,
              onChanged: _setLanguage,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _open,
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Open a book'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Records that a paragraph is built, for finding the reader's place.
class _Tracked extends StatefulWidget {
  final int index;
  final Map<int, BuildContext> onScreen;
  final Widget child;
  const _Tracked({
    super.key,
    required this.index,
    required this.onScreen,
    required this.child,
  });

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void dispose() {
    if (widget.onScreen[widget.index] == context) {
      widget.onScreen.remove(widget.index);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onScreen[widget.index] = context;
    return widget.child;
  }
}
