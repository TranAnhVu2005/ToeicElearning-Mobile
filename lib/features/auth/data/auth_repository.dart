import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_token_storage.dart';

class AuthRepository {
  AuthRepository(this._client, this._storage);
  final DioClient _client;
  final SecureTokenStorage _storage;

  Future<dynamic> apiGet(String path, {Map<String, dynamic>? query}) async =>
      (await _client.dio.get(path, queryParameters: query)).data;

  Future<dynamic> apiPost(String path, {Object? data}) async =>
      (await _client.dio.post(path, data: data)).data;

  Future<dynamic> apiPut(String path, {Object? data}) async =>
      (await _client.dio.put(path, data: data)).data;

  Future<dynamic> apiPatch(String path, {Object? data}) async =>
      (await _client.dio.patch(path, data: data)).data;

  Future<dynamic> apiDelete(String path) async =>
      (await _client.dio.delete(path)).data;

  Future<List<int>> apiBytes(String path) async {
    final response = await _client.dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? const [];
  }

  Future<dynamic> apiUpload(String path, Map<String, dynamic> fields) async =>
      (await _client.dio.post(path, data: FormData.fromMap(fields))).data;

  Future<Map<String, dynamic>> login(String identifier, String password) =>
      _authenticate('/auth/login', {
        'identifier': identifier,
        'userPassword': password,
      });

  Future<Map<String, dynamic>> register(Map<String, String> body) =>
      _authenticate('/auth/register', body);

  Future<Map<String, dynamic>> google(String idToken) =>
      _authenticate('/auth/google', {'idToken': idToken});

  Future<Map<String, dynamic>> _authenticate(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.dio.post(path, data: body);
    final data = _data(response.data);
    final token = data['accessToken'] as String?;
    if (token == null || token.isEmpty) {
      throw const FormatException('Phản hồi đăng nhập thiếu accessToken.');
    }
    await _storage.write(token);
    return data;
  }

  Future<Map<String, dynamic>> me() async =>
      _data((await _client.dio.get('/user/me')).data);

  Future<void> presence() async => _client.dio.post('/user/presence');

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String email,
    required String phone,
    String? avatar,
    String? imagePath,
  }) async {
    final fields = <String, dynamic>{
      'userName': name,
      'userEmail': email,
      'userNumberphone': phone,
    };
    if (avatar != null) fields['userAvatar'] = avatar;
    if (imagePath != null) {
      fields['file'] = await MultipartFile.fromFile(imagePath);
    }
    final form = FormData.fromMap(fields);
    return _data(
      (await _client.dio.patch('/user/updateprofile', data: form)).data,
    );
  }

  Future<void> changePassword(String oldPassword, String newPassword) async {
    await _client.dio.post(
      '/user/changepassword',
      data: {'oldPassword': oldPassword, 'newPassword': newPassword},
    );
  }

  Future<void> setPassword(String googleIdToken, String password) async {
    await _client.dio.post(
      '/user/setpassword',
      data: {'googleIdToken': googleIdToken, 'newUserPassword': password},
    );
  }

  Future<List<Map<String, dynamic>>> history({String? testId}) async {
    final query = <String, dynamic>{};
    if (testId != null) query['testId'] = testId;
    return _list(
      (await _client.dio.get('/exam/history', queryParameters: query)).data,
    );
  }

  Future<List<Map<String, dynamic>>> payments({int page = 1}) async => _list(
    (await _client.dio.get(
      '/payments/me',
      queryParameters: {'page': page, 'size': 10},
    )).data,
  );

  Future<Map<String, dynamic>> vipCheckout(String testId) async => _data(
    (await _client.dio.post(
      '/payments/vip/checkout',
      data: {'testId': testId},
    )).data,
  );

  Future<Map<String, dynamic>> paymentStatus(
    String transactionReference,
  ) async =>
      _data((await _client.dio.get('/payments/me/$transactionReference')).data);

  Future<Map<String, dynamic>> submitTeacherApplication(
    String statement,
  ) async => _data(
    (await _client.dio.post(
      '/teacher-applications',
      data: {'statement': statement},
    )).data,
  );

  Future<Map<String, dynamic>> myTeacherApplication() async {
    final response = (await _client.dio.get('/teacher-applications/me')).data;
    if (response is Map && response['data'] == null) return {};
    return _data(response);
  }

  Future<Map<String, dynamic>> notifications({
    bool unreadOnly = false,
    String category = 'ALL',
    int page = 1,
    int size = 20,
  }) async => _data(
    (await _client.dio.get(
      '/notifications/me',
      queryParameters: {
        'unreadOnly': unreadOnly,
        'category': category,
        'page': page,
        'size': size,
      },
    )).data,
  );

  Future<Map<String, dynamic>> notificationUnreadCount() async =>
      _data((await _client.dio.get('/notifications/me/unread-count')).data);

  Future<void> markNotificationRead(String id) async =>
      _client.dio.patch('/notifications/$id/read');

  Future<void> markAllNotificationsRead() async =>
      _client.dio.patch('/notifications/read-all');

  Future<void> deleteNotification(String id) async =>
      _client.dio.delete('/notifications/$id');

  Future<void> deleteReadNotifications() async =>
      _client.dio.delete('/notifications/read');

  Future<List<Map<String, dynamic>>> exams({
    int page = 1,
    int size = 10,
    String category = 'ALL',
    String keyword = '',
  }) async => _list(
    (await _client.dio.get(
      '/exam/list',
      queryParameters: {
        'numberPage': page,
        'sizeOfPage': size,
        'category': category,
        if (keyword.isNotEmpty) 'keyWord': keyword,
      },
    )).data,
  );

  Future<Map<String, dynamic>> examCatalog({
    int page = 1,
    int size = 10,
    String category = 'ALL',
    String keyword = '',
  }) async => _data(
    (await _client.dio.get(
      '/exam/list',
      queryParameters: {
        'numberPage': page,
        'sizeOfPage': size,
        'category': category,
        if (keyword.isNotEmpty) 'keyWord': keyword,
      },
    )).data,
  );

  Future<Map<String, dynamic>> examAccess(String testId) async =>
      _data((await _client.dio.get('/exam/$testId/access')).data);

  Future<List<Map<String, dynamic>>> examComments(String testId) async =>
      _list((await _client.dio.get('/exam/$testId/comments')).data);

  Future<Map<String, dynamic>> addExamComment(
    String testId,
    String content,
  ) async => _data(
    (await _client.dio.post(
      '/exam/$testId/comments',
      data: {'content': content},
    )).data,
  );

  Future<Map<String, dynamic>> updateExamComment(
    String commentId,
    String content,
  ) async => _data(
    (await _client.dio.put(
      '/exam/comments/$commentId',
      data: {'content': content},
    )).data,
  );

  Future<void> deleteExamComment(String commentId) async =>
      _client.dio.delete('/exam/comments/$commentId');

  Future<Map<String, dynamic>> examDetails(String testId) async =>
      _data((await _client.dio.get('/exam/$testId')).data);

  Future<Map<String, dynamic>> examPart(String testId, int part) async =>
      _data((await _client.dio.get('/exam/$testId/parts/$part')).data);

  Future<Map<String, dynamic>> startExamSession({
    required String testId,
    required String mode,
    List<int>? partNumbers,
    String? sourceResultId,
    String? assignmentId,
    int? durationLimitMinutes,
  }) async => _data(
    (await _client.dio.post(
      '/exam/sessions',
      data: {
        'testId': testId,
        'mode': mode,
        'partNumbers': partNumbers,
        'assignmentId': assignmentId,
        'sourceResultId': sourceResultId,
        'restartActive': false,
        'durationLimitMinutes': durationLimitMinutes,
      },
    )).data,
  );

  Future<Map<String, dynamic>> saveExamAnswers(
    String sessionId,
    List<Map<String, dynamic>> answers,
  ) async => _data(
    (await _client.dio.patch(
      '/exam/sessions/$sessionId/answers',
      data: {'answers': answers},
    )).data,
  );

  Future<void> cancelExamSession(String sessionId) async =>
      _client.dio.delete('/exam/sessions/$sessionId');

  Future<Map<String, dynamic>> submitExam(Map<String, dynamic> body) async =>
      _data((await _client.dio.post('/exam/submit', data: body)).data);

  Future<Map<String, dynamic>> examResult(String resultId) async =>
      _data((await _client.dio.get('/exam/results/$resultId')).data);

  Future<Map<String, dynamic>> examDictation(String testId) async =>
      _data((await _client.dio.get('/exam/$testId/dictation')).data);

  Future<Map<String, dynamic>> aiChat(Map<String, dynamic> body) async =>
      _data((await _client.dio.post('/ai/chat', data: body)).data);

  Future<Map<String, dynamic>> aiVoiceChat({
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
      'audio': await MultipartFile.fromFile(
        audioPath,
        filename: 'nuna_voice.wav',
      ),
      ...?(resultId == null ? null : {'resultId': resultId}),
      ...?(questionId == null ? null : {'questionId': questionId}),
      ...?(questionNumber == null ? null : {'questionNumber': questionNumber}),
      ...?(pageContext == null ? null : {'pageContext': pageContext}),
      'historyJson': historyJson,
      'languageHint': languageHint,
      if (clientTranscript != null && clientTranscript.isNotEmpty)
        'clientTranscript': clientTranscript,
    });
    return _data((await _client.dio.post('/ai/voice-chat', data: form)).data);
  }

  Future<List<int>> aiTts(String text, String lang) async {
    final response = await _client.dio.post<List<int>>(
      '/ai/tts',
      data: {'text': text, 'lang': lang},
      options: Options(responseType: ResponseType.bytes),
    );
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw const FormatException('Phản hồi TTS không có dữ liệu âm thanh.');
    }
    return data;
  }

  static Map<String, dynamic> _data(dynamic value) {
    if (value is Map && value['data'] is Map) {
      return Map<String, dynamic>.from(value['data'] as Map);
    }
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Phản hồi API không hợp lệ.');
  }

  static List<Map<String, dynamic>> _list(dynamic value) {
    final data = value is Map ? value['data'] : value;
    if (data is List) {
      return data.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (data is Map && data['content'] is List) {
      return (data['content'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    throw const FormatException('Phản hồi danh sách không hợp lệ.');
  }
}
