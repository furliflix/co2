import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:co2/cloud/cloud_prefs.dart';
import 'package:co2/cloud/cloud_provider.dart';
import 'package:co2/cloud/webdav_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('网盘目录包含所有要求接入的服务和教程', () {
    final ids = cloudProviders.map((p) => p.id).toSet();
    expect(ids, containsAll(<String>[
      'jianguoyun',
      'nas',
      '123pan',
      'huawei',
      'aliyun',
      'quark',
      'onedrive',
      'gdrive',
      'baidu',
    ]));
    for (final provider in cloudProviders) {
      expect(provider.steps, isNotEmpty);
      expect(provider.summary, isNotEmpty);
    }
  });

  test('WebDAV 能建目录、上传、列表和下载', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final files = <String, Uint8List>{};
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final path = request.uri.path;
      if (request.method == 'MKCOL') {
        request.response.statusCode = 201;
        await request.response.close();
        return;
      }
      if (request.method == 'PROPFIND') {
        final body = StringBuffer(
          '<?xml version="1.0"?><d:multistatus xmlns:d="DAV:">',
        );
        body.write('<d:response><d:href>/dav/co2/</d:href></d:response>');
        for (final name in files.keys) {
          body.write('<d:response><d:href>/dav/co2/'
              '${Uri.encodeComponent(name)}</d:href></d:response>');
        }
        body.write('</d:multistatus>');
        request.response.statusCode = 207;
        request.response.headers.contentType =
            ContentType('application', 'xml', charset: 'utf-8');
        request.response.write(body.toString());
        await request.response.close();
        return;
      }
      if (request.method == 'PUT') {
        final chunks = await request.fold<List<int>>(
          <int>[],
          (all, chunk) => all..addAll(chunk),
        );
        files[path.split('/').last] = Uint8List.fromList(chunks);
        request.response.statusCode = 201;
        await request.response.close();
        return;
      }
      if (request.method == 'GET') {
        final bytes = files[path.split('/').last];
        if (bytes == null) {
          request.response.statusCode = 404;
        } else {
          request.response.statusCode = 200;
          request.response.add(bytes);
        }
        await request.response.close();
        return;
      }
      request.response.statusCode = 405;
      await request.response.close();
    });

    final client = WebDavClient(
      config: CloudConfig(
        providerId: 'test',
        serverUrl: 'http://127.0.0.1:${server.port}/dav/',
        username: 'user',
        folder: 'co2',
      ),
      password: 'pass',
    );
    await client.test();
    final bytes = Uint8List.fromList(utf8.encode('hello co2'));
    await client.upload('work.co2', bytes);
    final remote = await client.list();
    expect(remote.map((file) => file.name), contains('work.co2'));
    expect(await client.download('work.co2'), bytes);
  });
}
