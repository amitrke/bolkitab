import 'package:bolkitab/engines/system_voice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only an installed, offline Hindi voice counts', () {
    Map<String, String> voice(String locale, String network, String features) =>
        {'locale': locale, 'network_required': network, 'features': features};
    expect(isInstalledHindiVoice(voice('hi-IN', '0', '')), isTrue);
    expect(isInstalledHindiVoice(voice('hi-IN', '0', 'notInstalled')), isFalse);
    expect(isInstalledHindiVoice(voice('hi-IN', '1', '')), isFalse);
    expect(isInstalledHindiVoice(voice('en-US', '0', '')), isFalse);
  });
}
