import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/prescription_scan.dart';
import '../domain/prescription_scanner.dart';
import 'scan_exception.dart';

/// Scanner d'ordonnance compatible avec un proxy backend de production.
///
/// En production, passer uniquement RODIUM_PROXY_URL. La clé Rodium reste
/// alors sur le serveur et n'est jamais embarquée dans l'APK.
class RodiumPrescriptionScanner implements PrescriptionScanner {
  final http.Client _client;
  final String _apiKey;
  final String _endpoint;

  static const String _defaultEndpoint =
      'https://api.rodiumai.io/v1/chat/completions';
  static const Duration _requestTimeout = Duration(seconds: 45);

  RodiumPrescriptionScanner({
    http.Client? client,
    String? apiKey,
    String? endpoint,
  }) : _client = client ?? http.Client(),
       _apiKey =
           apiKey ??
           const String.fromEnvironment('RODIUM_API_KEY', defaultValue: ''),
       _endpoint =
           endpoint ??
           const String.fromEnvironment('RODIUM_PROXY_URL', defaultValue: '');

  @override
  Future<PrescriptionScan> scan(File imageFile) async {
    if (_endpoint.isEmpty && _apiKey.isEmpty) {
      throw const ScanException(
        'Le service de scan n’est pas configuré. Réessayez plus tard.',
      );
    }

    if (!await imageFile.exists()) {
      throw const ScanException(
        'La photo sélectionnée est introuvable. Reprenez la photo de l’ordonnance.',
      );
    }

    final bytes = await imageFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const ScanException(
        'La photo sélectionnée est vide. Reprenez la photo de l’ordonnance.',
      );
    }

    final base64Image = base64Encode(bytes);
    final body = jsonEncode({
      'model': 'google/gemini-2.5-flash',
      'messages': [
        {
          'role': 'system',
          'content':
              'Tu es un assistant médical d’extraction d’ordonnances pour l’Afrique francophone. '
              'Extrais le premier médicament principal avec son dosage et son conditionnement. '
              'Ne devine jamais une information illisible. Réponds UNIQUEMENT par un objet JSON valide : '
              '{"medicine_name":"...","dosage":"...","packaging":"...","confidence":0.95}',
        },
        {
          'role': 'user',
          'content': [
            {
              'type': 'text',
              'text':
                  'Analyse cette ordonnance médicale et identifie le nom exact du médicament, le dosage et le conditionnement.',
            },
            {
              'type': 'image_url',
              'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
            },
          ],
        },
      ],
      'temperature': 0.1,
      'max_tokens': 1000,
      'response_format': {'type': 'json_object'},
    });

    final headers = <String, String>{'Content-Type': 'application/json'};
    // Avec un proxy, aucune clé secrète n'est envoyée depuis l'application.
    if (_endpoint.isEmpty) {
      headers['Authorization'] = 'Bearer $_apiKey';
    }

    try {
      final response = await _client
          .post(
            Uri.parse(_endpoint.isEmpty ? _defaultEndpoint : _endpoint),
            headers: headers,
            body: body,
          )
          .timeout(_requestTimeout);

      if (response.statusCode != 200) {
        throw _exceptionForStatus(response.statusCode);
      }

      return _parseResponse(response.bodyBytes);
    } on ScanException {
      rethrow;
    } on TimeoutException {
      throw const ScanException(
        'Le service de scan met trop de temps à répondre. Vérifiez votre connexion puis réessayez.',
      );
    } on SocketException {
      throw const ScanException(
        'Connexion impossible. Vérifiez votre connexion Internet puis réessayez.',
      );
    } on http.ClientException {
      throw const ScanException(
        'Connexion impossible au service de scan. Réessayez dans quelques instants.',
      );
    } on FormatException {
      throw const ScanException(
        'Le service de scan a renvoyé une réponse illisible. Réessayez avec une photo plus nette.',
      );
    } catch (_) {
      throw const ScanException(
        'Une erreur est survenue pendant l’analyse. Réessayez dans quelques instants.',
      );
    }
  }

  ScanException _exceptionForStatus(int statusCode) {
    switch (statusCode) {
      case 401:
      case 403:
        return const ScanException(
          'Le service de scan est temporairement indisponible. Réessayez plus tard.',
        );
      case 408:
      case 504:
        return const ScanException(
          'Le service de scan n’a pas répondu à temps. Réessayez.',
        );
      case 429:
        return const ScanException(
          'Le service de scan est très sollicité. Attendez un peu puis réessayez.',
        );
      case 500:
      case 502:
      case 503:
        return const ScanException(
          'Le service de scan est momentanément indisponible. Réessayez plus tard.',
        );
      default:
        return const ScanException(
          'Le service de scan a rencontré un problème. Réessayez plus tard.',
        );
    }
  }

  PrescriptionScan _parseResponse(List<int> responseBytes) {
    final data = jsonDecode(utf8.decode(responseBytes));
    final content = data['choices']?[0]?['message']?['content'];
    if (content is! String || content.trim().isEmpty) {
      throw const ScanException(
        'Aucun médicament n’a pu être identifié. Utilisez une photo nette et bien éclairée.',
      );
    }

    var cleanJson = content.trim();
    if (cleanJson.startsWith('```json')) cleanJson = cleanJson.substring(7);
    if (cleanJson.startsWith('```')) cleanJson = cleanJson.substring(3);
    if (cleanJson.endsWith('```')) {
      cleanJson = cleanJson.substring(0, cleanJson.length - 3);
    }

    final parsed = jsonDecode(cleanJson.trim());
    if (parsed is! Map<String, dynamic>) {
      throw const ScanException(
        'La réponse du scan est invalide. Réessayez avec une photo plus nette.',
      );
    }

    final medicineName = parsed['medicine_name'];
    if (medicineName is! String || medicineName.trim().isEmpty) {
      throw const ScanException(
        'Aucun médicament n’a pu être identifié. Vérifiez la photo de l’ordonnance.',
      );
    }

    final rawConfidence = parsed['confidence'];
    final confidence = rawConfidence is num
        ? rawConfidence.toDouble().clamp(0.0, 1.0).toDouble()
        : 0.0;

    return PrescriptionScan(
      medicineName: medicineName.trim(),
      dosage: _optionalString(parsed['dosage']),
      packaging: _optionalString(parsed['packaging']),
      confidence: confidence,
    );
  }

  String? _optionalString(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }
}
