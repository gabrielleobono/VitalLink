import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vitallink/features/scan_ai/data/rodium_prescription_scanner.dart';
import 'package:vitallink/features/scan_ai/data/scan_exception.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.statusCode, {this.body});

  final int statusCode;
  final String? body;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final responseBody = body ?? '';
    return http.StreamedResponse(
      Stream.value(utf8.encode(responseBody)),
      statusCode,
      headers: const {'content-type': 'application/json'},
    );
  }
}

void main() {
  late File imageFile;

  setUp(() async {
    imageFile = File(
      '${Directory.systemTemp.path}/vitallink_scan_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
    )..writeAsBytesSync([1, 2, 3]);
  });

  tearDown(() async {
    if (await imageFile.exists()) await imageFile.delete();
  });

  test(
    'ne simule aucun résultat lorsque le service est mal configuré',
    () async {
      final scanner = RodiumPrescriptionScanner(endpoint: '', apiKey: '');

      expect(
        () => scanner.scan(imageFile),
        throwsA(
          isA<ScanException>().having(
            (error) => error.message,
            'message',
            contains('pas configuré'),
          ),
        ),
      );
    },
  );

  test('analyse une réponse valide du proxy', () async {
    final scanner = RodiumPrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      client: _FakeClient(
        200,
        body:
            '{"choices":[{"message":{"content":"{\\"medicine_name\\":\\"Paracétamol\\",\\"confidence\\":0.91}"}}]}',
      ),
    );

    final result = await scanner.scan(imageFile);

    expect(result.medicineName, 'Paracétamol');
    expect(result.confidence, 0.91);
  });

  test('retourne un message adapté au quota du service', () async {
    final scanner = RodiumPrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      client: _FakeClient(429),
    );

    expect(
      () => scanner.scan(imageFile),
      throwsA(
        isA<ScanException>().having(
          (error) => error.message,
          'message',
          contains('très sollicité'),
        ),
      ),
    );
  });
}
