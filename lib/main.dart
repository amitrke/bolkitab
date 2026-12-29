import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engines/engine.dart';
import 'engines/gemma_translation.dart';
import 'engines/mlkit_translation.dart';
import 'engines/nvidia_translation.dart';
import 'engines/system_voice.dart';
import 'playback/audio_handler.dart';
import 'reading/paragraph_preparer.dart';
import 'reading/reading_controller.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final translator = MlKitTranslation();
  final voices = await SystemVoice.available();
  final voice = voices.first;
  final translators = <TranslationEngine>[
    translator,
    if (await GemmaTranslation.isSupported()) GemmaTranslation(),
    await NvidiaTranslation.load(),
  ];
  final controller = ReadingController(
    ParagraphPreparer(
      translator,
      voice,
      Directory(p.join(support.path, 'cache')),
    ),
    PlayerOutput(),
  );
  final handler = await ReadingAudioHandler.start(controller);
  runApp(
    BolKitabApp(
      home: HomePage(
        controller: controller,
        handler: handler,
        engines: [translator, voice],
        translators: translators,
        voices: voices,
        bookFile: File(p.join(support.path, 'book.epub')),
        preferences: await SharedPreferences.getInstance(),
      ),
    ),
  );
}

class BolKitabApp extends StatelessWidget {
  final Widget home;
  const BolKitabApp({super.key, required this.home});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BolKitab',
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: home,
  );
}
