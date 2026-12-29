import 'dart:convert';

import 'package:bolkitab/engines/engine.dart';
import 'package:bolkitab/engines/nvidia_translation.dart';
import 'package:bolkitab/engines/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemorySecrets implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String name) async => values[name];
  @override
  Future<void> write(String name, String value) async =>
      value.isEmpty ? values.remove(name) : values[name] = value;
}

void main() {
  test('sends the context with the saved key and reads the reply', () async {
    late http.Request sent;
    final secrets = MemorySecrets();
    final engine = await NvidiaTranslation.load(
      secrets: secrets,
      client: MockClient((request) async {
        sent = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '<think>hm</think> वह गई। '},
                },
              ],
            }),
          ),
          200,
        );
      }),
    );
    expect(await engine.isReady(), isFalse);
    await engine.save(apiKey: ' test-key ', model: '');
    expect(await engine.isReady(), isTrue);

    expect(await engine.translate('She left.', earlier: ['Meera.']), 'वह गई।');
    expect(sent.headers['Authorization'], 'Bearer test-key');
    expect(sent.body, contains('Meera.'));

    await engine.save(apiKey: '', model: '');
    expect(secrets.values.containsKey('nvidia_key'), isFalse);
  });

  test('a refused key says so', () async {
    final engine = await NvidiaTranslation.load(
      secrets: MemorySecrets()..values['nvidia_key'] = 'wrong',
      client: MockClient((_) async => http.Response('{}', 401)),
    );
    await expectLater(
      engine.translate('Hello.'),
      throwsA(
        isA<EngineException>().having(
          (e) => e.message,
          'message',
          contains('key'),
        ),
      ),
    );
  });
}
