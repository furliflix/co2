// ignore_for_file: deprecated_member_use

/// 全工程唯一的 Material 入口。
///
/// 上游 3.50 把 Material 拆成了 material_ui 包；鸿蒙版 Flutter（3.41）
/// 还没有这个包，这里统一走 framework 自带的 material.dart——3.50 里
/// 它仍然存在（标记为 deprecated），两边都能编译。
library;

export 'package:flutter/material.dart';
