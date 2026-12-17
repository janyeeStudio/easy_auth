import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'easy_auth_models.dart';

/// Public presentation settings only. Sessions and credentials never go here.
class TenantConfigCache {
  TenantConfigCache({
    required String baseUrl,
    required this.tenantId,
    required this.sceneId,
  }) : issuer = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  final String issuer;
  final String tenantId;
  final String sceneId;

  String get key =>
      'easy_auth_tenant_config_v2:${base64Url.encode(utf8.encode(jsonEncode([issuer, tenantId, sceneId])))}';

  Future<TenantConfig?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return null;
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['version'] != 2 ||
          value['issuer'] != issuer ||
          value['tenant_id'] != tenantId ||
          value['scene_id'] != sceneId) {
        return null;
      }
      final data = value['data'] as Map<String, dynamic>;
      if (data['tenant_id'] != tenantId ||
          data['supported_channels'] is! List) {
        return null;
      }
      return TenantConfig.fromJson(data);
    } catch (_) {
      // Corrupt or unavailable storage must not prevent login.
      return null;
    }
  }

  Future<void> write(TenantConfig config) async {
    if (config.tenantId != tenantId) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        key,
        jsonEncode({
          'version': 2,
          'issuer': issuer,
          'tenant_id': tenantId,
          'scene_id': sceneId,
          'saved_at': DateTime.now().toUtc().toIso8601String(),
          'data': config.toJson(),
        }),
      );
    } catch (_) {
      // Successful network configuration remains usable if storage is full.
    }
  }
}
