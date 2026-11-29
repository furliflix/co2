import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'cloud_prefs.dart';
import 'webdav_types.dart';

class WebDavClient {
  WebDavClient({
    required this.config,
    required this.password,
    this.timeout = const Duration(seconds: 20),
  });

  final CloudConfig config;
  final String password;
  final Duration timeout;

  static bool get supported => true;

  String get _auth =>
      'Basic ${base64Encode(utf8.encode('${config.username}:$password'))}';

  List<String> get _folderSegments => config.folder
      .split('/')
      .where((segment) => segment.trim().isNotEmpty)
      .toList();

  Uri _baseUri() {
    var raw = config.serverUrl.trim();
    if (raw.isEmpty) {
      throw const CloudException('请先填写服务器地址');
    }
    if (!raw.endsWith('/')) raw = '$raw/';
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) {
      throw const CloudException('服务器地址格式不正确');
    }
    return uri;
  }

  Uri _uri({String? name, int folderDepth = -1}) {
    final base = _baseUri();
    final segments = _folderSegments;
    final count = folderDepth < 0 ? segments.length : folderDepth;
    final parts = <String>[
      ...segments.take(count),
      ?name,
    ];
    if (parts.isEmpty) return base;
    final path = parts.map(Uri.encodeComponent).join('/');
    return base.resolve(name == null ? '$path/' : path);
  }

  Future<HttpClient> _client() async {
    final client = HttpClient()..connectionTimeout = timeout;
    if (config.allowSelfSigned) {
      client.badCertificateCallback = (cert, host, port) => true;
    }
    return client;
  }

  Map<String, String> get _headers => {
        if (config.username.isNotEmpty) HttpHeaders.authorizationHeader: _auth,
        'User-Agent': 'CO2-WebDAV/1.0',
      };

  Future<_Response> _send(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    String? body,
  }) async {
    final client = await _client();
    try {
      final request = await client.openUrl(method, uri).timeout(timeout);
      _headers.forEach(request.headers.set);
      headers?.forEach(request.headers.set);
      if (body != null) {
        final bytes = utf8.encode(body);
        request.headers.contentType =
            ContentType('application', 'xml', charset: 'utf-8');
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(timeout);
      final data = await response
          .fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk))
          .timeout(timeout);
      return _Response(response.statusCode, response.reasonPhrase, data);
    } on SocketException catch (error) {
      throw CloudException('无法连接服务器：${error.message}');
    } on HttpException catch (error) {
      throw CloudException('网络请求失败：${error.message}');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> test() async {
    await _ensureFolder();
    final response = await _send(
      'PROPFIND',
      _uri(),
      headers: const {'Depth': '0'},
      body: _propfindBody,
    );
    if (response.status != 207 && response.status != 200) {
      throw CloudException('WebDAV 返回 ${response.status} ${response.reason ?? ''}');
    }
  }

  Future<void> _ensureFolder() async {
    final segments = _folderSegments;
    if (segments.isEmpty) return;
    for (var i = 1; i <= segments.length; i++) {
      final response = await _send(
        'MKCOL',
        _uri(folderDepth: i),
      );
      // 405 = 已存在；301/302 = 服务端规范化路径；2xx 都是成功。
      if (response.status >= 200 && response.status < 300) continue;
      if (response.status == 405 || response.status == 409) continue;
      if (response.status == 301 || response.status == 302) continue;
      throw CloudException(
        '创建远端目录失败：${response.status} ${response.reason ?? ''}',
      );
    }
  }

  Future<List<RemoteFile>> list() async {
    await _ensureFolder();
    final response = await _send(
      'PROPFIND',
      _uri(),
      headers: const {'Depth': '1'},
      body: _propfindBody,
    );
    if (response.status != 207 && response.status != 200) {
      throw CloudException('读取远端目录失败：${response.status}');
    }
    final xml = utf8.decode(response.data, allowMalformed: true);
    final hrefs = RegExp(
      r'<[^>]*href[^>]*>(.*?)</[^>]*href>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(xml);
    final seen = <String>{};
    final files = <RemoteFile>[];
    for (final match in hrefs) {
      final raw = _unescape(match.group(1) ?? '').trim();
      if (raw.isEmpty || raw.endsWith('/')) continue;
      final path = Uri.decodeComponent(Uri.parse(raw).path);
      final name = path.split('/').last;
      if (!name.toLowerCase().endsWith('.co2')) continue;
      if (!seen.add(name)) continue;
      files.add(RemoteFile(name: name, size: 0));
    }
    files.sort((a, b) => a.name.compareTo(b.name));
    return files;
  }

  Future<void> upload(String name, Uint8List bytes) async {
    await _ensureFolder();
    final client = await _client();
    try {
      final request = await client
          .putUrl(_uri(name: name))
          .timeout(timeout);
      _headers.forEach(request.headers.set);
      request.headers.set('Overwrite', 'T');
      request.headers.contentType =
          ContentType('application', 'octet-stream');
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close().timeout(timeout);
      await response.drain<void>();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CloudException(
          '上传失败：${response.statusCode} ${response.reasonPhrase}',
        );
      }
    } on SocketException catch (error) {
      throw CloudException('无法连接服务器：${error.message}');
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> download(String name) async {
    final client = await _client();
    try {
      final request = await client.getUrl(_uri(name: name)).timeout(timeout);
      _headers.forEach(request.headers.set);
      final response = await request.close().timeout(timeout);
      final data = await response
          .fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk))
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw CloudException('下载失败：${response.statusCode}');
      }
      return Uint8List.fromList(data);
    } finally {
      client.close(force: true);
    }
  }

  static const _propfindBody = '''<?xml version="1.0" encoding="utf-8"?>
<d:propfind xmlns:d="DAV:">
  <d:prop>
    <d:displayname/>
    <d:getcontentlength/>
    <d:resourcetype/>
  </d:prop>
</d:propfind>''';

  static String _unescape(String value) => value
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
}

class _Response {
  const _Response(this.status, this.reason, this.data);

  final int status;
  final String? reason;
  final List<int> data;
}
