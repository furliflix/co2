import 'dart:typed_data';

import 'package:co2/paint/abr/abr_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// 造一个 v6.1 的 ABR：一个 samp 块、一支 8 位 RLE 笔尖。
Uint8List buildV6({int width = 4, int height = 4, int alpha = 200}) {
  final body = BytesBuilder();
  body.addByte(0x24); // '$' 锚点
  body.add('12345678-1234-1234-1234-123456789012'.codeUnits.take(36).toList());
  body.addByte(0);
  while (body.length < 47) {
    body.addByte(0);
  }

  final header = ByteData(19);
  header.setInt32(0, 0); // top
  header.setInt32(4, 0); // left
  header.setInt32(8, height); // bottom
  header.setInt32(12, width); // right
  header.setUint16(16, 8); // depth
  header.setUint8(18, 1); // RLE
  body.add(header.buffer.asUint8List());

  final rowTable = ByteData(height * 2);
  for (var y = 0; y < height; y++) {
    rowTable.setUint16(y * 2, 2);
  }
  body.add(rowTable.buffer.asUint8List());

  for (var y = 0; y < height; y++) {
    body.addByte(257 - width); // PackBits 重复运行
    body.addByte(alpha);
  }

  final entry = body.takeBytes();
  final samp = BytesBuilder();
  final length = ByteData(4)..setUint32(0, entry.length);
  samp.add(length.buffer.asUint8List());
  samp.add(entry);
  while (samp.length % 4 != 0) {
    samp.addByte(0);
  }
  final payload = samp.takeBytes();

  final file = BytesBuilder();
  final head = ByteData(4)
    ..setUint16(0, 6)
    ..setUint16(2, 1);
  file.add(head.buffer.asUint8List());
  file.add('8BIM'.codeUnits);
  file.add('samp'.codeUnits);
  final blockLength = ByteData(4)..setUint32(0, payload.length);
  file.add(blockLength.buffer.asUint8List());
  file.add(payload);
  while (file.length % 4 != 0) {
    file.addByte(0);
  }
  return file.takeBytes();
}

/// 造一个 v1 的旧格式文件：笔刷数量写在头部第二个 u16。
Uint8List buildLegacyV1({int width = 4, int height = 4}) {
  final file = BytesBuilder();
  final head = ByteData(4)
    ..setUint16(0, 1)
    ..setUint16(2, 1);
  file.add(head.buffer.asUint8List());

  final record = BytesBuilder();
  record.add((ByteData(2)..setUint16(0, 2)).buffer.asUint8List()); // 类型 2
  final entry = BytesBuilder();
  final header = ByteData(19);
  header.setInt32(0, 0);
  header.setInt32(4, 0);
  header.setInt32(8, height);
  header.setInt32(12, width);
  header.setUint16(16, 8);
  header.setUint8(18, 0); // raw
  entry.add(ByteData(4).buffer.asUint8List()); // 未知
  entry.add(ByteData(2).buffer.asUint8List()); // 未知
  entry.addByte(0); // 未知
  entry.add(ByteData(8).buffer.asUint8List()); // 4 × i16
  entry.add(header.buffer.asUint8List());
  for (var i = 0; i < width * height; i++) {
    entry.addByte(i * 16);
  }
  final entryBytes = entry.takeBytes();
  record.add((ByteData(4)..setUint32(0, entryBytes.length)).buffer.asUint8List());
  record.add(entryBytes);
  file.add(record.takeBytes());
  return file.takeBytes();
}

void main() {
  test('解析 v6 的采样笔尖（PackBits）', () {
    final tips = AbrParser.parse(buildV6());
    expect(tips, hasLength(1));
    expect(tips.first.width, 4);
    expect(tips.first.height, 4);
    expect(tips.first.alpha.length, 16);
    expect(tips.first.alpha.every((v) => v == 200), isTrue);
  });

  test('解析 v1 旧格式的原始像素', () {
    final tips = AbrParser.parse(buildLegacyV1());
    expect(tips, hasLength(1));
    expect(tips.first.alpha[0], 0);
    expect(tips.first.alpha[5], 80);
    expect(tips.first.alpha[15], 240);
  });

  test('非 ABR 文件给出可读错误', () {
    expect(
      () => AbrParser.parse(Uint8List.fromList(List.filled(32, 7))),
      throwsA(isA<AbrException>()),
    );
  });

  test('截断的文件不会越界崩溃', () {
    final full = buildV6();
    final truncated = Uint8List.sublistView(full, 0, full.length - 6);
    expect(
      () => AbrParser.parse(truncated),
      anyOf(returnsNormally, throwsA(isA<AbrException>())),
    );
  });
}
