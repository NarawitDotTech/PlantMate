import 'dart:typed_data';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class PlantNetRemoteDataSource {
  final Dio _dio;

  PlantNetRemoteDataSource()
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://my-api.plantnet.org/v2',
        ));

  Future<Map<String, dynamic>> identifyPlant(
    Uint8List imageBytes, {
    String fileName = 'plant.jpg',
  }) async {
    final plantNetKey = dotenv.env['PLANTNET_API_KEY'] ?? '';

    if (plantNetKey.isEmpty) {
      return _identifyWithGemini(imageBytes, fileName: fileName);
    }

    try {
      final formData = FormData.fromMap({
        'images': MultipartFile.fromBytes(imageBytes, filename: fileName),
        'organs': 'leaf',
      });

      final response = await _dio.post(
        '/identify/all',
        queryParameters: {'api-key': plantNetKey},
        data: formData,
      );

      if (response.statusCode == 200) {
        return response.data;
      } else {
        throw Exception('Failed to identify plant: ${response.statusCode}');
      }
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        return _identifyWithGemini(imageBytes, fileName: fileName);
      }
      throw Exception('PlantNet Error: $e');
    } catch (e) {
      throw Exception('PlantNet Error: $e');
    }
  }

  Future<Map<String, dynamic>> _identifyWithGemini(
    Uint8List imageBytes, {
    required String fileName,
  }) async {
    final geminiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
    if (geminiKey.isEmpty) {
      throw Exception('No Gemini key configured for fallback identification.');
    }

    final mimeType = _mimeTypeFromFileName(fileName);
    final response = await _dio.post(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$geminiKey',
      data: {
        'contents': [
          {
            'parts': [
              {
                'text':
                    'Identify the plant in this image and respond as strict JSON with this schema only: '
                    '{"scientific_name":"string","common_name":"string","confidence_percent":number,'
                    '"alternatives":[{"name":"string","confidence_percent":number}]}'
              },
              {
                'inline_data': {
                  'mime_type': mimeType,
                  'data': base64Encode(imageBytes),
                }
              }
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.2,
          'responseMimeType': 'application/json',
        }
      },
    );

    if (response.statusCode != 200) {
      throw Exception('Gemini fallback failed: ${response.statusCode}');
    }

    final text = response.data['candidates']?[0]?['content']?['parts']?[0]?['text'];
    if (text == null) {
      throw Exception('Gemini fallback returned no content.');
    }

    final parsed = _parseJsonObject(text as String);
    final primaryScientific =
        (parsed['scientific_name'] ?? parsed['name'] ?? 'Unknown species').toString();
    final commonName = (parsed['common_name'] ?? '').toString();
    final confidencePercent = (parsed['confidence_percent'] as num?)?.toDouble() ?? 65.0;
    final alternatives = (parsed['alternatives'] as List?) ?? const [];

    final results = <Map<String, dynamic>>[
      {
        'score': (confidencePercent / 100).clamp(0.0, 1.0),
        'species': {
          'scientificNameWithoutAuthor': primaryScientific,
          'commonNames': commonName.isEmpty ? <String>[] : <String>[commonName],
        }
      }
    ];

    for (final alt in alternatives.take(4)) {
      if (alt is! Map) continue;
      final name = (alt['name'] ?? '').toString();
      if (name.isEmpty) continue;
      final altConfidence = (alt['confidence_percent'] as num?)?.toDouble() ?? 40.0;
      results.add({
        'score': (altConfidence / 100).clamp(0.0, 1.0),
        'species': {
          'scientificNameWithoutAuthor': name,
          'commonNames': <String>[],
        }
      });
    }

    return {'results': results};
  }

  Map<String, dynamic> _parseJsonObject(String raw) {
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      final start = raw.indexOf('{');
      final end = raw.lastIndexOf('}');
      if (start >= 0 && end > start) {
        final candidate = raw.substring(start, end + 1);
        return jsonDecode(candidate) as Map<String, dynamic>;
      }
      throw Exception('Unable to parse fallback JSON response.');
    }
  }

  String _mimeTypeFromFileName(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
