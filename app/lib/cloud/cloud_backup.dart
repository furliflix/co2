import '../paint/document/document_store.dart';
import 'cloud_prefs.dart';
import 'webdav_client.dart';
import 'webdav_types.dart';

typedef CloudProgress = void Function(int done, int total, String message);

/// 作品备份/恢复：把本地 .co2 传到 WebDAV，或把远端 .co2 拉回本地。
class CloudBackup {
  const CloudBackup._();

  static bool get supported => WebDavClient.supported;

  static WebDavClient _client(CloudConfig config, String password) =>
      WebDavClient(config: config, password: password);

  static Future<void> test(CloudConfig config, String password) async {
    if (config.serverUrl.trim().isEmpty) {
      throw const CloudException('请先填写服务器地址');
    }
    await _client(config, password).test();
  }

  static Future<int> backup(
    CloudConfig config,
    String password, {
    CloudProgress? onProgress,
  }) async {
    if (config.serverUrl.trim().isEmpty) {
      throw const CloudException('请先填写服务器地址');
    }
    final files = await DocumentStore.list(limit: 1000);
    if (files.isEmpty) return 0;
    final client = _client(config, password);
    await client.test();
    var done = 0;
    for (final file in files) {
      final bytes = await DocumentStore.read(file.path);
      final name = file.path.split(RegExp(r'[/\\]')).last;
      onProgress?.call(done, files.length, '正在上传 $name');
      await client.upload(name, bytes);
      done++;
    }
    onProgress?.call(done, files.length, '备份完成');
    return done;
  }

  static Future<List<RemoteFile>> remoteFiles(
    CloudConfig config,
    String password,
  ) async {
    final client = _client(config, password);
    await client.test();
    return client.list();
  }

  static Future<int> restoreAll(
    CloudConfig config,
    String password, {
    CloudProgress? onProgress,
  }) async {
    final files = await remoteFiles(config, password);
    final client = _client(config, password);
    var done = 0;
    for (final file in files) {
      onProgress?.call(done, files.length, '正在下载 ${file.name}');
      final bytes = await client.download(file.name);
      final title = file.name.replaceAll('.co2', '');
      final path = await DocumentStore.newPath(title);
      await DocumentStore.write(path, bytes);
      done++;
    }
    onProgress?.call(done, files.length, '恢复完成');
    return done;
  }
}
