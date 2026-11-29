import 'dart:typed_data';

import 'cloud_prefs.dart';
import 'webdav_types.dart';

/// 浏览器端无法直接做 WebDAV：大多数网盘不返回 CORS 头。
/// 云备份在 Android/桌面端使用；网页端保留本地导出与分享。
class WebDavClient {
  WebDavClient({
    required this.config,
    required this.password,
    this.timeout = const Duration(seconds: 20),
  });

  final CloudConfig config;
  final String password;
  final Duration timeout;

  static bool get supported => false;

  static const _message =
      '网页端受浏览器 CORS 限制，暂时不能直接连接 WebDAV。请使用 Android/桌面端，或先在设置里导出作品。';

  Future<void> test() async => throw const CloudException(_message);
  Future<List<RemoteFile>> list() async => throw const CloudException(_message);
  Future<void> upload(String name, Uint8List bytes) async =>
      throw const CloudException(_message);
  Future<Uint8List> download(String name) async =>
      throw const CloudException(_message);
}
