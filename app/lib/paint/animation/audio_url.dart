import 'dart:typed_data';

import 'audio_url_io.dart' if (dart.library.js_interop) 'audio_url_web.dart'
    as impl;

/// 把音频字节变成播放器可用的 URL：移动端落临时文件，网页端 blob URL。
Future<String?> audioUrlFor(Uint8List bytes, String name) =>
    impl.audioUrlFor(bytes, name);
