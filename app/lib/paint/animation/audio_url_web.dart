// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> audioUrlFor(Uint8List bytes, String name) async {
  final blob = html.Blob([bytes], 'audio/mpeg');
  return html.Url.createObjectUrlFromBlob(blob);
}
