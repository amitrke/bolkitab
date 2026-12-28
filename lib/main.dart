import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engines/mlkit_translation.dart';
import 'engines/piper_voice.dart';
import 'playback/audio_handler.dart';
import 'reading/paragraph_preparer.dart';
import 'reading/reading_controller.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final translator = MlKitTranslation();
  final voice = PiperVoice();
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
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.indigo,
      brightness: Brightness.dark,
    ),
    home: home,
  );
}
