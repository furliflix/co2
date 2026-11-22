import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String?> audioUrlFor(Uint8List bytes, String name) async {
  final dir = await getTemporaryDirectory();
  final safe = name.replaceAll(RegExp(r'[^\w.-]'), '_');
  final file = File('${dir.path}/co2_audio_$safe');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
