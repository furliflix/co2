import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 鸿蒙走原生 DocumentViewPicker；其他平台继续用 file_picker。
bool get isHarmony =>
    !kIsWeb && Platform.operatingSystem.toLowerCase() == 'ohos';

const MethodChannel _channel = MethodChannel('co2/files');

class PlatformFiles {
  const PlatformFiles._();

  static Future<Uint8List?> pickBytes(List<String> extensions) async {
    if (isHarmony) {
      final data = await _channel.invokeMethod<String>('pick');
      if (data == null) return null;
      return base64Decode(data);
    }
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (files.isEmpty) return null;
    return files.first.readAsBytes();
  }

  /// 鸿蒙返回保存到的 URI；其他平台返回 null，调用方继续走分享。
  static Future<String?> saveBytes(Uint8List bytes, String name) async {
    if (!isHarmony) return null;
    return _channel.invokeMethod<String>('save', {
      'name': name,
      'data': base64Encode(bytes),
    });
  }
}
