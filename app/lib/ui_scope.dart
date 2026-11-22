import 'package:flutter/widgets.dart';

import 'design/appearance.dart';
import 'design/layout_prefs.dart';
import 'i18n/i18n.dart';

/// 屏幕级重建：外观或语言一变，整棵子树重新构建。
///
/// 根部的 ListenableBuilder 只重建 MaterialApp，已经压进 Navigator 的路由
/// 不会跟着重建（home 是 const，Navigator 甚至察觉不到变化），所以每个
/// 屏幕要自己挂这个监听。颜色 token 是普通 getter，不挂监听不会变色。
class ScreenScope extends StatelessWidget {
  const ScreenScope({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Appearance.mode,
        I18n.language,
        LayoutPrefs.mode,
      ]),
      builder: (context, _) => builder(context),
    );
  }
}
