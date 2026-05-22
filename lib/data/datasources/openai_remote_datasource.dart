import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Uses Google Gemini Flash — free tier: 1,500 req/day, no credit card needed.
// Get a key at https://aistudio.google.com/apikey
class OpenAiRemoteDataSource {
  final Dio _dio;

  OpenAiRemoteDataSource()
      : _dio = Dio(
          BaseOptions(
            headers: {'Content-Type': 'application/json'},
          ),
        );

  Future<String> getChatbotResponse(
    List<Map<String, String>> messages, {
    List<Map<String, dynamic>> gardenPlants = const [],
  }) async {
    final apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

    // Gemini requires alternating user/model turns starting with user.
    // Filter out the initial assistant greeting and map roles accordingly.
    final contents = messages
        .where((m) => m['role'] != 'system')
        .map((m) => {
              'role': m['role'] == 'assistant' ? 'model' : 'user',
              'parts': [
                {'text': m['content'] ?? ''}
              ],
            })
        .toList();

    // Drop leading model turns so conversation always starts with user.
    while (contents.isNotEmpty && contents.first['role'] == 'model') {
      contents.removeAt(0);
    }

    final gardenContext = gardenPlants.isEmpty
        ? 'No plants are currently listed in the garden.'
        : gardenPlants
            .map(
              (plant) =>
                  '- ${plant['name']} (${plant['species'] ?? 'Unknown species'}), '
                  'health: ${plant['health'] ?? 'Unknown'}, '
                  'last watered: ${plant['watered'] ?? 'Unknown'}, '
                  'sunlight: ${plant['sunlight'] ?? 'Unknown'}, '
                  'soil: ${plant['soil'] ?? 'Unknown'}',
            )
            .join('\n');

    try {
      final response = await _dio.post(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey',
        data: {
          'system_instruction': {
            'parts': [
              {
                'text': 'You are the AI Plant Doctor for the Plant mate app. '
                    'You specialize in plant diseases, gardening advice, '
                    'soil, watering, and sunlight tips. Use the user garden '
                    'context below whenever relevant and mention plant names '
                    'from their garden if they ask generally about "my plants". '
                    'If they ask for all plants, list them first before giving advice. '
                    'Be concise and helpful.\n\n'
                    'User garden data:\n$gardenContext',
              }
            ]
          },
          'contents': contents,
          'generationConfig': {'temperature': 0.7},
        },
      );

      if (response.statusCode == 200) {
        return response.data['candidates'][0]['content']['parts'][0]['text']
            as String;
      } else {
        throw Exception('Failed to get response from Gemini');
      }
    } catch (e) {
      throw Exception('Gemini Error: $e');
    }
  }
}
