import 'package:bolkitab/engines/system_voice.dart';
import 'package:bolkitab/language.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only an installed, offline Hindi voice counts', () {
    Map<String, String> voice(String locale, String network, String features) =>
        {'locale': locale, 'network_required': network, 'features': features};
    expect(isInstalledVoice(voice('hi-IN', '0', ''), hindi), isTrue);
    expect(
      isInstalledVoice(voice('hi-IN', '0', 'notInstalled'), hindi),
      isFalse,
    );
    expect(isInstalledVoice(voice('hi-IN', '1', ''), hindi), isFalse);
    expect(isInstalledVoice(voice('en-US', '0', ''), hindi), isFalse);
  });
}
