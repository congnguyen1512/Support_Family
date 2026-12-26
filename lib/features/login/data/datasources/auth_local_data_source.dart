import 'dart:convert';

import 'package:family_guard/core/network/api_client.dart';
import 'package:family_guard/core/network/api_constants.dart';
import 'package:family_guard/core/realtime/supabase_realtime_config.dart';
import 'package:family_guard/core/storage/session_storage.dart';
import 'package:family_guard/features/login/data/models/auth_session_model.dart';
import 'package:family_guard/features/login/domain/entities/auth_session.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

abstract class AuthLocalDataSource implements AuthTokenProvider {
  Future<void> saveSession(AuthSession session);
  Future<AuthSessionModel?> getSavedSession();
  Future<void> clearSession();
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  AuthLocalDataSourceImpl(this._storage);

  final SessionStorage _storage;

  /// Dùng chung để nhiều yêu cầu cùng lúc chỉ gia hạn một lần.
  static Future<AuthSessionModel?>? _refreshing;

  @override
  Future<void> clearSession() {
    return _storage.clear();
  }

  @override
  Future<AuthSessionModel?> getSavedSession() async {
    final json = await _storage.readJson();
    if (json == null || json.isEmpty) {
      return null;
    }

    return AuthSessionModel.fromStoredJson(json);
  }

  @override
  Future<String?> getAccessToken() async {
    var session = await getSavedSession();
    if (session != null && _isExpired(session)) {
      session = await (_refreshing ??= _refresh(
        session,
      ).whenComplete(() => _refreshing = null));
    }
    final token = session?.accessToken.trim();
    if (token == null || token.isEmpty) {
      return null;
    }
    return token;
  }

  static bool _isExpired(AuthSession session) {
    final expiresAt = session.expiresAt;
    return expiresAt != null &&
        session.refreshToken.trim().isNotEmpty &&
        DateTime.now().millisecondsSinceEpoch ~/ 1000 >= expiresAt - 60;
  }

  /// Phiên đăng nhập chỉ sống khoảng một giờ. Gia hạn để người dùng không phải
  /// đăng nhập lại và lịch nhắc vẫn đồng bộ được khi app đã tắt.
  Future<AuthSessionModel?> _refresh(AuthSessionModel session) async {
    try {
      final response = await http
          .post(
            Uri.parse(
              '${SupabaseRealtimeConfig.url}/auth/v1/token'
              '?grant_type=refresh_token',
            ),
            headers: const {
              'apikey': SupabaseRealtimeConfig.anonKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'refresh_token': session.refreshToken}),
          )
          .timeout(ApiConstants.requestTimeout);
      if (response.statusCode != 200) {
        debugPrint('Không gia hạn được phiên: HTTP ${response.statusCode}');
        // Tiến trình chạy nền có thể vừa gia hạn xong và lưu token mới.
        return getSavedSession();
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      // Có thể vừa đăng xuất hoặc đổi tài khoản trong lúc chờ.
      final current = await getSavedSession();
      if (current == null || current.refreshToken != session.refreshToken) {
        return current;
      }
      final renewed = AuthSessionModel.fromEntity(
        current.copyWith(
          accessToken: json['access_token'] as String,
          refreshToken: json['refresh_token'] as String,
          expiresAt: json['expires_at'] as int?,
        ),
      );
      await saveSession(renewed);
      return renewed;
    } catch (error) {
      debugPrint('Không gia hạn được phiên: ${error.runtimeType}');
      return session;
    }
  }

  @override
  Future<void> saveSession(AuthSession session) {
    final model = AuthSessionModel.fromEntity(session);
    return _storage.writeJson(model.toJson());
  }
}
