import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

/// Repository cập nhật hồ sơ cá nhân, ảnh đại diện và đổi/đặt mật khẩu.
class ProfileRepository {
  const ProfileRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> update({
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
      ...?(avatar == null ? null : {'userAvatar': avatar}),
      ...?(imagePath == null
          ? null
          : {'file': await MultipartFile.fromFile(imagePath)}),
    };
    return ApiClient.mapData(await _api.patch('/user/updateprofile', data: FormData.fromMap(fields)));
  }

  Future<void> changePassword(String oldPassword, String newPassword) async =>
      _api.post('/user/changepassword', data: {'oldPassword': oldPassword, 'newPassword': newPassword});

  Future<void> setPassword(String googleIdToken, String password) async =>
      _api.post('/user/setpassword', data: {'googleIdToken': googleIdToken, 'newUserPassword': password});

}
