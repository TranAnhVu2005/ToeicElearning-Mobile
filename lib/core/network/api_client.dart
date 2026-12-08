import 'package:dio/dio.dart';

import 'dio_client.dart';

/// Kết quả phân trang chuẩn từ `PageResponse<T>` của Spring Boot backend.
class ApiPage {
  const ApiPage({
    required this.content,
    required this.pageNumber,
    required this.pageSize,
    required this.totalElements,
    required this.totalPages,
    required this.isFirst,
    required this.isLast,
  });

  final List<Map<String, dynamic>> content;
  final int pageNumber;
  final int pageSize;
  final int totalElements;
  final int totalPages;
  final bool isFirst;
  final bool isLast;
}

/// Lớp bao bọc các thao tác HTTP cơ bản (GET/POST/PUT/PATCH/DELETE/upload/bytes)
/// và chuẩn hóa dữ liệu từ khung `ApiResponse<T>` của backend.
class ApiClient {
  ApiClient(this._client);

  final DioClient _client;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async =>
      (await _client.dio.get(path, queryParameters: query)).data;

  Future<dynamic> post(String path, {Object? data}) async =>
      (await _client.dio.post(path, data: data)).data;

  Future<dynamic> put(String path, {Object? data}) async =>
      (await _client.dio.put(path, data: data)).data;

  Future<dynamic> patch(String path, {Object? data}) async =>
      (await _client.dio.patch(path, data: data)).data;

  Future<dynamic> delete(String path) async =>
      (await _client.dio.delete(path)).data;

  /// Tải dữ liệu nhị phân (ví dụ: stream byte PDF private kèm JWT).
  Future<List<int>> getBytes(String path) async {
    final response = await _client.dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? const [];
  }

  Future<dynamic> upload(String path, Map<String, dynamic> fields) async =>
      (await _client.dio.post(path, data: FormData.fromMap(fields))).data;

  Future<dynamic> uploadForm(String path, FormData form) async =>
      (await _client.dio.post(path, data: form)).data;

  /// Gửi POST và nhận dữ liệu nhị phân (ví dụ: âm thanh `audio/mpeg` từ `/api/ai/tts`).
  Future<List<int>> postBytes(String path, {Object? data}) async {
    final response = await _client.dio.post<List<int>>(
      path,
      data: data,
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? const [];
  }

  /// Trích xuất đối tượng `Map` từ trường `data` của `ApiResponse`.
  static Map<String, dynamic> mapData(dynamic value) {
    final data = value is Map && value['data'] is Map ? value['data'] : value;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Phản hồi đối tượng từ máy chủ không hợp lệ.');
  }

  /// Trích xuất danh sách `Map` từ `data.content` hoặc `data` dạng List.
  static List<Map<String, dynamic>> listData(dynamic value) {
    final data = value is Map ? value['data'] : value;
    final rows = data is Map ? data['content'] : data;
    if (rows is List) {
      return rows.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    throw const FormatException('Phản hồi danh sách từ máy chủ không hợp lệ.');
  }

  /// Trích xuất đầy đủ thông tin phân trang (`ApiPage`) từ `PageResponse`.
  static ApiPage pageData(dynamic value) {
    final data = value is Map ? value['data'] : value;
    if (data is! Map) {
      throw const FormatException('Phản hồi phân trang không hợp lệ.');
    }
    final rawContent = data['content'];
    if (rawContent is! List) {
      throw const FormatException('Thiếu danh sách content trong phân trang.');
    }
    final content = rawContent
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    final pageNumber = (data['pageNumber'] as num?)?.toInt() ?? 1;
    final pageSize = (data['pageSize'] as num?)?.toInt() ?? content.length;
    final totalElements =
        (data['totalElements'] as num?)?.toInt() ?? content.length;
    final totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
    final isFirst = data['isFirst'] as bool? ?? (pageNumber <= 1);
    final isLast = data['isLast'] as bool? ?? (pageNumber >= totalPages);
    return ApiPage(
      content: content,
      pageNumber: pageNumber,
      pageSize: pageSize,
      totalElements: totalElements,
      totalPages: totalPages,
      isFirst: isFirst,
      isLast: isLast,
    );
  }
}
