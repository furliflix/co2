// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:html' as html;

/// 浏览器端偏好：localStorage。刷新后语言和深浅还在。
String? readPref(String key) => html.window.localStorage[key];

void writePref(String key, String value) {
  html.window.localStorage[key] = value;
}
