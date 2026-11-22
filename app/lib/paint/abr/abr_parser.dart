import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// ABR 里解析出来的一支采样笔尖：一张 8 位灰度蒙版。
class AbrTip {
  const AbrTip({
    required this.width,
    required this.height,
    required this.alpha,
    this.name = '',
  });

  final int width;
  final int height;

  /// 长度 width * height，0–255。
  final Uint8List alpha;
  final String name;
}

class AbrException implements Exception {
  const AbrException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Photoshop .abr 笔刷文件的读取器。
///
/// 只解析「采样笔尖」（位图），不解析画笔动态参数描述符（desc）：
/// 那些参数决定抖动、散布等行为，超出当前引擎的能力范围。
/// 程序化笔刷（只有描述符、没有位图）会被跳过。
class AbrParser {
  const AbrParser._();

  static const int _maxDimension = 8192;
  static const int _maxTips = 64;

  static List<AbrTip> parse(Uint8List bytes) {
    if (bytes.length < 8) throw AbrException(t('文件太小，不是 ABR'));

    final reader = _Reader(bytes, 0);
    final major = reader.u16();
    final minor = reader.u16();

    if (major == 1 || major == 2) {
      return _parseLegacy(bytes, major, minor);
    }
    if (major == 6 || major == 7 || major == 9 || major == 10) {
      return _parseBlocks(bytes, major, minor);
    }
    throw AbrException(t('不支持的 ABR 版本：{major}', {'major': '$major'}));
  }

  // ------------------------------------------------------------ 8BIM 块

  static List<AbrTip> _parseBlocks(
    Uint8List bytes,
    int major,
    int minor,
  ) {
    final tips = <AbrTip>[];
    var offset = 4;

    while (offset + 12 <= bytes.length && tips.length < _maxTips) {
      final reader = _Reader(bytes, offset);
      if (reader.string(4) != '8BIM') break;
      final key = reader.string(4);
      final length = reader.u32();
      final start = reader.offset;
      final end = start + length;
      if (end > bytes.length || end < start) {
        throw AbrException(t('区块长度越界'));
      }

      if (key == 'samp') {
        tips.addAll(_parseSamp(bytes, start, end, major, minor));
      }

      // 每个区块按 4 字节对齐。
      offset = end + ((4 - end % 4) % 4);
    }

    return tips;
  }

  static List<AbrTip> _parseSamp(
    Uint8List bytes,
    int start,
    int end,
    int major,
    int minor,
  ) {
    final tips = <AbrTip>[];
    var cursor = start;

    while (cursor + 4 <= end && tips.length < _maxTips) {
      final length = _Reader(bytes, cursor).u32();
      if (length == 0) break;

      final entryStart = cursor + 4;
      final entryEnd = entryStart + length;
      if (entryEnd > end || entryEnd < entryStart) break;

      final tip = _parseEntry(bytes, entryStart, entryEnd, major, minor);
      if (tip != null) tips.add(tip);

      final aligned = entryEnd + ((4 - entryEnd % 4) % 4);
      cursor = aligned <= end ? aligned : end;
    }

    return tips;
  }

  static AbrTip? _parseEntry(
    Uint8List bytes,
    int start,
    int end,
    int major,
    int minor,
  ) {
    final name = _entryName(bytes, start);

    // 位图头的位置随版本而变。先按规范位置试，失败再在前 2KB 里扫描：
    // 有些导出器写的是不带 UUID 锚点的变体，偏移会整体移动。
    final expected = (major == 6 && minor == 1) ? start + 47 : start + 301;
    final direct = _headerAt(bytes, expected, end);
    if (direct != null) {
      return _decode(bytes, expected, direct, end, name);
    }

    final scanned = _scanHeaderOffset(bytes, start, end);
    if (scanned == null) return null;
    return _decode(bytes, scanned, _headerAt(bytes, scanned, end)!, end, name);
  }

  static String _entryName(Uint8List bytes, int start) {
    // 条目体以 '$' + 36 字节 UUID + NUL 开头。
    if (start + 38 <= bytes.length && bytes[start] == 0x24) {
      final raw = String.fromCharCodes(bytes.sublist(start + 1, start + 37));
      final short = raw.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
      if (short.isNotEmpty) {
        return short.substring(0, math.min(8, short.length)).toUpperCase();
      }
    }
    return '';
  }

  static int? _scanHeaderOffset(Uint8List bytes, int start, int end) {
    final limit = math.min(end - 19, start + 2048);
    for (var offset = start + 19; offset <= limit; offset++) {
      if (_headerAt(bytes, offset, end) != null) return offset;
    }
    return null;
  }

  static _Header? _headerAt(Uint8List bytes, int offset, int end) {
    if (offset < 0 || offset + 19 > end) return null;

    final reader = _Reader(bytes, offset);
    final top = reader.i32();
    final left = reader.i32();
    final bottom = reader.i32();
    final right = reader.i32();
    final depth = reader.u16();
    final compression = reader.u8();

    final header = _Header(top, left, bottom, right, depth, compression);
    final width = header.width;
    final height = header.height;
    if (width <= 0 || height <= 0) return null;
    if (width > _maxDimension || height > _maxDimension) return null;
    if (depth != 8 && depth != 16) return null;
    if (compression > 2) return null;

    final dataStart = offset + 19;
    final bpp = header.bytesPerPixel;
    switch (compression) {
      case 0:
        if (dataStart + width * height * bpp > end) return null;
      case 1:
        if (dataStart + height * 2 > end) return null;
      case 2:
        if (dataStart + 8 > end) return null;
    }

    return header;
  }

  static AbrTip? _decode(
    Uint8List bytes,
    int headerOffset,
    _Header header,
    int end,
    String name,
  ) {
    if (headerOffset + 19 > end) return null;
    final alpha = _readPixels(bytes, headerOffset + 19, header, end);
    if (alpha == null) return null;
    return AbrTip(
      width: header.width,
      height: header.height,
      alpha: alpha,
      name: name,
    );
  }

  static Uint8List? _readPixels(
    Uint8List bytes,
    int start,
    _Header header,
    int end,
  ) {
    final width = header.width;
    final height = header.height;
    final bpp = header.bytesPerPixel;
    final expected = width * height * bpp;
    if (expected <= 0 || expected > 256 << 20) return null;

    if (header.compression == 0) {
      if (start + expected > end) return null;
      final alpha = Uint8List(width * height);
      for (var i = 0; i < width * height; i++) {
        alpha[i] = bytes[start + i * bpp];
      }
      return alpha;
    }

    if (header.compression == 1) {
      if (start + height * 2 > end) return null;
      var cursor = start;
      final rowLengths = List<int>.generate(height, (_) {
        final value = (bytes[cursor] << 8) | bytes[cursor + 1];
        cursor += 2;
        return value;
      });

      final alpha = Uint8List(width * height);
      final row = Uint8List(width * bpp);
      for (var y = 0; y < height; y++) {
        final rowStart = cursor;
        final rowEnd = math.min(cursor + rowLengths[y], end);
        cursor = rowStart + rowLengths[y];
        if (rowStart >= end) break;
        row.fillRange(0, row.length, 0);
        _unpackBits(bytes, rowStart, rowEnd, row);
        for (var x = 0; x < width; x++) {
          alpha[y * width + x] = row[x * bpp];
        }
      }
      return alpha;
    }

    if (header.compression == 2) {
      final compressed = bytes.sublist(start, end);
      try {
        final raw = _inflate(compressed);
        if (raw.length < expected) return null;
        final alpha = Uint8List(width * height);
        for (var i = 0; i < width * height; i++) {
          alpha[i] = raw[i * bpp];
        }
        return alpha;
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  /// PackBits（TIFF/Macintosh）解压。超出目标长度的部分截断——
  /// 实测有些导出器会写出越界的 run，Photoshop 自己也是按行宽裁剪。
  static void _unpackBits(Uint8List src, int start, int end, Uint8List out) {
    var s = start;
    var d = 0;
    while (s < end && d < out.length) {
      var n = src[s++];
      if (n < 128) {
        final count = n + 1;
        for (var i = 0; i < count && d < out.length && s < end; i++) {
          out[d++] = src[s++];
        }
      } else if (n > 128) {
        final count = 257 - n;
        if (s >= end) break;
        final value = src[s++];
        for (var i = 0; i < count && d < out.length; i++) {
          out[d++] = value;
        }
      }
      // n == 128 是空操作
    }
  }

  // ------------------------------------------------------------ v1 / v2

  static List<AbrTip> _parseLegacy(Uint8List bytes, int major, int minor) {
    final tips = <AbrTip>[];
    final reader = _Reader(bytes, 4);
    // 旧格式头部第二个 u16 就是笔刷数量。
    final count = minor;

    for (var i = 0; i < count; i++) {
      if (reader.remaining < 8) break;
      final type = reader.u16();
      if (type != 2) break;

      final length = reader.u32();
      final entryEnd = reader.offset + length;
      if (entryEnd > bytes.length) break;

      reader.skip(4);
      reader.skip(2);
      if (major == 2) {
        final chars = reader.u32();
        reader.skip(chars * 2);
      }
      reader.skip(1);
      reader.skip(8);

      final header = _headerAt(bytes, reader.offset, entryEnd);
      AbrTip? tip;
      var pixelEnd = entryEnd;
      if (header != null) {
        final dataStart = reader.offset + 19;
        final alpha = _readPixels(bytes, dataStart, header, entryEnd);
        if (alpha != null) {
          tip = AbrTip(
            width: header.width,
            height: header.height,
            alpha: alpha,
          );
          pixelEnd = dataStart + _dataLength(header);
        }
      }
      if (tip != null) tips.add(tip);

      // 原始数据的条目长度可能算错，取两者较远的位置继续。
      reader.offset = math.max(entryEnd, pixelEnd);
    }

    return tips;
  }

  static int _dataLength(_Header header) {
    final bpp = header.bytesPerPixel;
    if (header.compression == 0) return header.width * header.height * bpp;
    return header.height * 2;
  }

  static Uint8List _inflate(Uint8List data) {
    return Uint8List.fromList(ZLibDecoder().decodeBytes(data));
  }
}

// ------------------------------------------------------------------ 辅助

class _Header {
  const _Header(
    this.top,
    this.left,
    this.bottom,
    this.right,
    this.depth,
    this.compression,
  );

  final int top;
  final int left;
  final int bottom;
  final int right;
  final int depth;
  final int compression;

  int get width => right - left;
  int get height => bottom - top;
  int get bytesPerPixel => depth ~/ 8;
}

class _Reader {
  _Reader(this.data, this.offset);

  final Uint8List data;
  int offset;

  int get remaining => data.length - offset;

  int u8() => data[offset++];

  int u16() {
    final value = (data[offset] << 8) | data[offset + 1];
    offset += 2;
    return value;
  }

  int u32() {
    final value = (data[offset] << 24) |
        (data[offset + 1] << 16) |
        (data[offset + 2] << 8) |
        data[offset + 3];
    offset += 4;
    return value & 0xFFFFFFFF;
  }

  int i32() {
    final value = u32();
    return value >= 0x80000000 ? value - 0x100000000 : value;
  }

  void skip(int count) {
    offset += count;
  }

  String string(int length) {
    final end = math.min(offset + length, data.length);
    final value = String.fromCharCodes(data.sublist(offset, end));
    offset = end;
    return value;
  }
}
