import 'package:co2/ui_kit.dart';

import 'app_info.dart';
import 'design/appearance.dart';
import 'design/co2_colors.dart';
import 'ui_scope.dart';
import 'design/co2_metrics.dart';
import 'design/co2_type.dart';
import 'i18n/i18n.dart';
import 'paint/ui/co2_chip.dart';
import 'paint/ui/press_scale.dart';

/// 设置：外观、语言、关于。
///
/// 原来主界面右上角只放「深浅切换」，改成一个设置入口——语言和关于
/// 也需要落点，不该再加第二个图标。
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ScreenScope(builder: _build);

  Widget _build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _Section(title: t('外观'), child: _appearance()),
                  _Section(title: t('语言'), child: _languages()),
                  _Section(title: t('关于'), child: _about()),
                  const SizedBox(height: M.lg),
                  Text(
                    '© 2026 $appOrganization',
                    style: T.micro.copyWith(color: C.disabled),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _appearance() {
    return AnimatedBuilder(
      animation: Appearance.mode,
      builder: (context, _) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final mode in AppearanceMode.values)
            Co2Chip(
              label: t(mode.label),
              active: Appearance.mode.value == mode,
              onTap: () => Appearance.setMode(mode),
            ),
        ],
      ),
    );
  }

  Widget _languages() {
    return AnimatedBuilder(
      animation: I18n.language,
      builder: (context, _) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final language in AppLanguage.values)
            Co2Chip(
              label: language.label,
              active: I18n.current == language,
              onTap: () => I18n.setLanguage(language),
            ),
        ],
      ),
    );
  }

  Widget _about() {
    final rows = <({String label, String value})>[
      (label: t('版本'), value: '$appVersion ($appBuild)'),
      (label: t('开发组织'), value: appOrganization),
      (label: t('开发者'), value: appDeveloper),
      (label: t('许可证'), value: appLicense),
      (label: t('网站'), value: appSite),
    ];
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 88, child: Text(row.label, style: T.caption)),
                Expanded(child: Text(row.value, style: T.value)),
              ],
            ),
          ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      decoration: BoxDecoration(
        color: C.panel,
        border: Border(bottom: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: M.minTouch,
            height: M.minTouch,
            child: PressScale(
              onTap: onBack,
              child: Center(
                child: Icon(Icons.arrow_back, size: 22, color: C.ink),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(t('设置'), style: T.label),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: M.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          child,
        ],
      ),
    );
  }
}
