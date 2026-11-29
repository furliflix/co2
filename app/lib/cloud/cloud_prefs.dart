import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;

class CloudConfig {
  const CloudConfig({
    this.providerId = '',
    this.serverUrl = '',
    this.username = '',
    this.folder = 'co2',
    this.allowSelfSigned = false,
  });

  static const empty = CloudConfig();

  final String providerId;
  final String serverUrl;
  final String username;
  final String folder;
  final bool allowSelfSigned;

  bool get configured => serverUrl.trim().isNotEmpty;

  CloudConfig copyWith({
    String? providerId,
    String? serverUrl,
    String? username,
    String? folder,
    bool? allowSelfSigned,
  }) {
    return CloudConfig(
      providerId: providerId ?? this.providerId,
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      folder: folder ?? this.folder,
      allowSelfSigned: allowSelfSigned ?? this.allowSelfSigned,
    );
  }

  Map<String, Object?> toJson() => {
        'provider': providerId,
        'server': serverUrl,
        'username': username,
        'folder': folder,
        'allowSelfSigned': allowSelfSigned,
      };

  static CloudConfig fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return empty;
    return CloudConfig(
      providerId: raw['provider'] as String? ?? '',
      serverUrl: raw['server'] as String? ?? '',
      username: raw['username'] as String? ?? '',
      folder: raw['folder'] as String? ?? 'co2',
      allowSelfSigned: raw['allowSelfSigned'] as bool? ?? false,
    );
  }
}

/// 云存储配置。密码只放在 [CloudSession] 里，不落盘。
class CloudPrefs {
  const CloudPrefs._();

  static final ValueNotifier<CloudConfig> config =
      ValueNotifier(CloudConfig.empty);

  static Future<void> load() async {
    try {
      String? rawText;
      if (kIsWeb) {
        rawText = web.readPref('co2.cloud');
      } else {
        final file = await _file();
        if (await file.exists()) rawText = await file.readAsString();
      }
      if (rawText == null || rawText.isEmpty) return;
      final raw = jsonDecode(rawText);
      if (raw is Map) {
        config.value = CloudConfig.fromJson(raw.cast<String, dynamic>());
      }
    } catch (_) {
      // 配置损坏就回到未设置，不影响本地作品。
    }
  }

  static Future<void> save(CloudConfig next) async {
    config.value = next;
    try {
      final text = jsonEncode(next.toJson());
      if (kIsWeb) {
        web.writePref('co2.cloud', text);
        return;
      }
      final file = await _file();
      await file.writeAsString(text);
    } catch (_) {
      // 存不了配置只影响下次是否要重填。
    }
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/cloud.json');
  }
}

/// 仅本次运行的密码。重启后需要重新输入，避免明文落盘。
class CloudSession {
  const CloudSession._();

  static String password = '';
}
