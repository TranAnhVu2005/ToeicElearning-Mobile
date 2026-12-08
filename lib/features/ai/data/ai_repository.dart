import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final aiRepositoryProvider = Provider(
  (ref) => AiRepository(ref.watch(apiClientProvider)),
);

/// Repository giao tiếp với các API Trợ lý AI Nuna (`/api/ai/chat`, `/voice-chat`, `/tts`).
class AiRepository {
  const AiRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> chat(Map<String, dynamic> body) async =>
      ApiClient.mapData(await _api.post('/ai/chat', data: body));

  Future<Map<String, dynamic>> voiceChat({
    required String audioPath,
    String? resultId,
    String? questionId,
    int? questionNumber,
    String? pageContext,
    required String historyJson,
    required String languageHint,
    String? clientTranscript,
  }) async {
    final form = FormData.fromMap({
      'audio': await MultipartFile.fromFile(audioPath, filename: 'nuna_voice.wav'),
      ...?(resultId == null ? null : {'resultId': resultId}),
      ...?(questionId == null ? null : {'questionId': questionId}),
      ...?(questionNumber == null ? null : {'questionNumber': questionNumber}),
      ...?(pageContext == null ? null : {'pageContext': pageContext}),
      'historyJson': historyJson,
      'languageHint': languageHint,
      ...?(clientTranscript == null || clientTranscript.isEmpty
          ? null
          : {'clientTranscript': clientTranscript}),
    });
    return ApiClient.mapData(await _api.uploadForm('/ai/voice-chat', form));
  }

  Future<List<int>> tts(String text, String lang) =>
      _api.postBytes('/ai/tts', data: {'text': text, 'lang': lang});
}
