import 'dart:io';

import 'package:bolkitab/engines/engine.dart';
import 'package:bolkitab/main.dart';
import 'package:bolkitab/playback/audio_handler.dart';
import 'package:bolkitab/reading/book_context.dart';
import 'package:bolkitab/reading/paragraph_preparer.dart';
import 'package:bolkitab/reading/reading_controller.dart';
import 'package:bolkitab/ui/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'epub_test.dart' show epub;
import 'fakes.dart';

class OtherTranslator extends FakeTranslator {
  @override
  String get id => 'other';
  @override
  String get label => 'Other translator';
}

class OtherVoice extends FakeVoice {
  @override
  String get id => 'other-voice';
  @override
  String get label => 'Other voice';
}

void main() {
  late Directory folder;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    folder = Directory.systemTemp.createTempSync('bolkitab');
  });
  tearDown(() => folder.deleteSync(recursive: true));

  /// Lets real file IO and the parsing isolate finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (i >= 8 && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        return;
      }
    }
  }

  /// For work that takes several turns of real file IO.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Future<void> start(
    WidgetTester tester,
    List<Engine> engines, {
    List<TranslationEngine> translators = const [],
    List<VoiceEngine> voices = const [],
  }) async {
    final controller = ReadingController(
      ParagraphPreparer(
        engines.whereType<TranslationEngine>().first,
        engines.whereType<VoiceEngine>().first,
        folder,
      ),
      FakeOutput(),
    );
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      BolKitabApp(
        home: HomePage(
          controller: controller,
          handler: ReadingAudioHandler(controller),
          engines: engines,
          translators: translators,
          voices: voices,
          bookFile: File('${folder.path}/book.epub'),
          preferences: preferences,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('offers the download first, then asks for a book', (
    tester,
  ) async {
    await start(tester, [FakeTranslator()..ready = false, FakeVoice()]);
    expect(find.text('Fake translation model'), findsOneWidget);
    expect(find.text('Fake voice model'), findsNothing);
    expect(find.text('Open a book'), findsNothing);

    await tester.tap(find.text('Download'));
    await settle(tester);
    expect(find.text('Download'), findsNothing);
    expect(find.text('Open a book'), findsOneWidget);
  });

  testWidgets('leaves a missing voice for one that is there', (tester) async {
    final phone = FakeVoice()..ready = false;
    final download = OtherVoice();
    await start(tester, [FakeTranslator(), phone], voices: [phone, download]);
    await tester.tap(find.text('Use Other voice instead'));
    await settle(tester);
    expect(find.text('Open a book'), findsOneWidget);
  });

  testWidgets('switches to another translator and back', (tester) async {
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    final other = OtherTranslator()..ready = false;
    final first = FakeTranslator();
    await start(tester, [first, FakeVoice()], translators: [first, other]);

    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.ensureVisible(find.text('Other translator'));
    await settle(tester);
    await tester.tap(find.text('Other translator'));
    await settle(tester);
    expect(find.text('Download'), findsOneWidget);

    await tester.tap(find.text('Use Google ML Kit instead'));
    await settle(tester);
    expect(find.text('First paragraph.'), findsOneWidget);
  });

  testWidgets('keeps the chosen speed and text size', (tester) async {
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    await start(tester, [FakeTranslator(), FakeVoice()]);
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.text('1.25×'));
    await tester.tap(find.text('Large'));
    await settle(tester);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('speed'), 1.25);
    expect(preferences.getDouble('textSize'), 1.25);
    final page = tester.widget<HomePage>(find.byType(HomePage));
    expect((page.controller.output as FakeOutput).speed, 1.25);
  });

  testWidgets('corrects a person in the book', (tester) async {
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    await start(tester, [FakeContextualTranslator(), FakeVoice()]);
    final people = tester.state(find.byType(HomePage)).widget as HomePage;
    await tester.runAsync(
      () => people.controller.preparer.book!.learn(0, [Character('Lisa')]),
    );

    await tester.tap(find.byTooltip('People in this book'));
    await settle(tester);
    await tester.tap(find.text('Lisa'));
    await settle(tester);
    await tester.tap(find.text('Woman'));
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Woman'), findsOneWidget);
    expect(people.controller.preparer.book!.characters.single.edited, isTrue);
  });

  testWidgets('shows the saved book and switches chapter from its title', (
    tester,
  ) async {
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    await start(tester, [FakeTranslator(), FakeVoice()]);
    expect(find.text('A Test Book'), findsOneWidget);
    expect(find.text('First paragraph.'), findsOneWidget);
    expect(find.text('Paragraph 1 of 4'), findsOneWidget);

    await tester.tap(find.text('A Test Book'));
    await settle(tester);
    await tester.tap(find.text('Section 2'));
    await settle(tester);
    expect(find.text('Second file.'), findsOneWidget);
    expect(find.text('First paragraph.'), findsNothing);
  });

  testWidgets('reads without a voice, translating what is on screen', (
    tester,
  ) async {
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    final voice = FakeVoice()..ready = false;
    final translator = FakeTranslator();
    await start(tester, [translator, voice]);
    await tester.tap(find.text('Read without a voice'));
    await settle(tester);

    await waitFor(tester, find.text('hi:First paragraph.'));
    expect(find.text('hi:First paragraph.'), findsOneWidget);
    expect(voice.spoken, isEmpty);
    await tester.tap(find.text('hi:First paragraph.'));
    await settle(tester);
    expect(find.text('First paragraph.'), findsOneWidget);
    await tester.tap(find.text('Next chapter'));
    await settle(tester);
    await waitFor(tester, find.text('hi:Second file.'));
    expect(find.text('hi:Second file.'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getInt('position'), 4);
  });

  testWidgets('translates nothing in the language already wanted', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    final translator = FakeTranslator()..ready = false;
    await start(tester, [translator, FakeVoice()]);
    expect(find.text('Download'), findsNothing);
    expect(find.text('First paragraph.'), findsOneWidget);
    await tester.tap(find.byTooltip('Read without a voice'));
    await settle(tester);
    expect(translator.translated, isEmpty);
  });

  testWidgets('opens at the saved place', (tester) async {
    SharedPreferences.setMockInitialValues({'position': 2});
    File('${folder.path}/book.epub').writeAsBytesSync(epub({}));
    await start(tester, [FakeTranslator(), FakeVoice()]);
    final top = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    expect(
      tester.getTopLeft(find.text('First paragraph.')).dy - top,
      lessThan(40),
    );
  });
}
