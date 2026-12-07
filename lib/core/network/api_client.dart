import 'package:dio/dio.dart';

import 'dio_client.dart';

/// Shared transport primitives. Endpoint semantics belong in feature repositories.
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

  Future<List<int>> postBytes(String path, {Object? data}) async {
    final response = await _client.dio.post<List<int>>(
      path,
      data: data,
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? const [];
  }

  static Map<String, dynamic> mapData(dynamic value) {
    final data = value is Map && value['data'] is Map ? value['data'] : value;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Invalid API object response.');
  }

  static List<Map<String, dynamic>> listData(dynamic value) {
    final data = value is Map ? value['data'] : value;
    final rows = data is Map ? data['content'] : data;
    if (rows is List) {
      return rows.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    throw const FormatException('Invalid API list response.');
  }
}
