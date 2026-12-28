import 'dart:io';

import 'package:bolkitab/main.dart';
import 'package:bolkitab/playback/audio_handler.dart';
import 'package:bolkitab/reading/paragraph_preparer.dart';
import 'package:bolkitab/reading/reading_controller.dart';
import 'package:bolkitab/ui/home_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  testWidgets('offers the download first, then only asks for a book', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final translator = FakeTranslator()..ready = false;
    final voice = FakeVoice();
    final nowhere = Directory('${Directory.systemTemp.path}/bolkitab-none');
    final controller = ReadingController(
      ParagraphPreparer(translator, voice, nowhere),
      FakeOutput(),
    );
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    await tester.pumpWidget(
      BolKitabApp(
        home: HomePage(
          controller: controller,
          handler: ReadingAudioHandler(controller),
          engines: [translator, voice],
          bookFile: File('${nowhere.path}/book.epub'),
          preferences: (await SharedPreferences.getInstance()),
        ),
      ),
    );
    await settle();
    expect(find.text('• Fake translation model'), findsOneWidget);
    expect(find.text('• Fake voice model'), findsNothing);
    expect(find.text('Open an EPUB'), findsOneWidget);

    await tester.tap(find.text('Download'));
    await settle();
    expect(find.text('Download'), findsNothing);
  });
}
