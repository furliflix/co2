import 'package:co2/ui_kit.dart';

import 'app_info.dart';
import 'design/appearance.dart';
import 'design/co2_colors.dart';
import 'design/layout_prefs.dart';
import 'design/performance_prefs.dart';
import 'ui_scope.dart';
import 'design/co2_metrics.dart';
import 'design/co2_type.dart';
import 'ai/ai_prefs.dart';
import 'ai/ai_provider.dart';
import 'ai/ai_settings_screen.dart';
import 'cloud/cloud_page.dart';
import 'cloud/cloud_prefs.dart';
import 'cloud/cloud_provider.dart';
import 'i18n/i18n.dart';
import 'paint/ui/pill_switch.dart';
import 'paint/ui/press_scale.dart';

/// 设置：外观、语言、关于。
///
/// 主界面只列条目，具体选项进各自的详情页——比把三组芯片挤在一屏里更好按。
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
            _TopBar(title: t('设置'), onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _Group(
                    children: [
                      _SettingRow(
                        icon: Icons.brightness_6_outlined,
                        title: t('外观'),
                        value: t(Appearance.mode.value.label),
                        onTap: () => _push(context, '外观', () => _AppearancePage()),
                      ),
                      _SettingRow(
                        icon: Icons.speed,
                        title: t('性能'),
                        value: t(PerformancePrefs.strokeCompression.value.labelKey),
                        onTap: () => _push(context, '性能', () => _PerformancePage()),
                      ),
                      _SettingRow(
                        icon: Icons.tune,
                        title: t('工具'),
                        value: t('吸管与填充'),
                        onTap: () => _push(context, '工具', () => _ToolsPage()),
                      ),
                      _SettingRow(
                        icon: Icons.devices_outlined,
                        title: t('布局'),
                        value: t(LayoutPrefs.mode.value.labelKey),
                        onTap: () => _push(context, '布局', () => _LayoutPage()),
                      ),
                      ValueListenableBuilder<AiConfig>(
                        valueListenable: AiPrefs.config,
                        builder: (context, config, _) {
                          final provider =
                              aiProviderById(config.providerId);
                          return _SettingRow(
                            icon: Icons.auto_awesome,
                            title: t('AI 模型'),
                            value: config.configured
                                ? '${provider?.name ?? ''} · ${config.model}'
                                : t('未配置'),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AiSettingsScreen(),
                              ),
                            ),
                          );
                        },
                      ),
                      ValueListenableBuilder<CloudConfig>(
                        valueListenable: CloudPrefs.config,
                        builder: (context, config, _) {
                          final provider =
                              cloudProviderById(config.providerId);
                          return _SettingRow(
                            icon: Icons.cloud_outlined,
                            title: t('云存储'),
                            value: config.configured
                                ? (provider?.name ?? t('已配置'))
                                : t('未设置'),
                            onTap: () => _push(
                              context,
                              '云存储',
                              () => const CloudPage(),
                            ),
                          );
                        },
                      ),
                      _SettingRow(
                        icon: Icons.translate,
                        title: t('语言'),
                        value: I18n.current.label,
                        onTap: () => _push(context, '语言', () => _LanguagePage()),
                      ),
                      _SettingRow(
                        icon: Icons.info_outline,
                        title: t('关于'),
                        value: '$appVersion ($appBuild)',
                        onTap: () => _push(context, '关于', () => const _AboutPage()),
                      ),
                    ],
                  ),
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

  void _push(BuildContext context, String title, Widget Function() page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScreenScope(
          // 注意传 builder 而不是 widget：通知重建时如果 child 是同一个实例，
          // Flutter 会整个跳过这棵子树，语言/外观看起来就没生效。
          builder: (context) =>
              _DetailScaffold(titleKey: title, child: page()),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: C.raised,
        borderRadius: BorderRadius.circular(M.rSm),
        border: Border.all(color: C.hairline, width: 1),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Container(height: 1, color: C.hairline),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: C.accent),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: T.value)),
            const SizedBox(width: 12),
            Text(value, style: T.caption.copyWith(color: C.muted)),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 18, color: C.disabled),
          ],
        ),
      ),
    );
  }
}

class _DetailScaffold extends StatelessWidget {
  const _DetailScaffold({required this.titleKey, required this.child});

  final String titleKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(title: t(titleKey), onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [child],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearancePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _Group(
      children: [
        for (final mode in AppearanceMode.values)
          _ChoiceRow(
            label: t(mode.label),
            selected: Appearance.mode.value == mode,
            onTap: () => Appearance.setMode(mode),
          ),
      ],
    );
  }
}

class _PerformancePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PerformancePrefs.sleepHiddenLayers,
        PerformancePrefs.pauseEffectsWhileDrawing,
        PerformancePrefs.strokeCompression,
        PerformancePrefs.undoLimit,
        PerformancePrefs.generalLevel,
        PerformancePrefs.diagnostics,
        PerformancePrefs.cpuLighting,
      ]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('通用性能优化'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          _Group(
            children: [
              for (final level in PerformanceLevel.values)
                _ChoiceRow(
                  label: t(level.labelKey),
                  selected: PerformancePrefs.generalLevel.value == level,
                  onTap: () {
                    PerformancePrefs.generalLevel.value = level;
                    PerformancePrefs.save();
                  },
                ),
            ],
          ),
          const SizedBox(height: M.lg),
          _Group(
            children: [
              _SwitchRow(
                label: t('休眠不可见图层'),
                value: PerformancePrefs.sleepHiddenLayers.value,
                onChanged: (v) {
                  PerformancePrefs.sleepHiddenLayers.value = v;
                  PerformancePrefs.save();
                },
              ),
              _SwitchRow(
                label: t('绘制时暂停滤镜'),
                value: PerformancePrefs.pauseEffectsWhileDrawing.value,
                onChanged: (v) {
                  PerformancePrefs.pauseEffectsWhileDrawing.value = v;
                  PerformancePrefs.save();
                },
              ),
              _SwitchRow(
                label: t('笔触诊断'),
                value: PerformancePrefs.diagnostics.value,
                onChanged: (v) {
                  PerformancePrefs.diagnostics.value = v;
                  PerformancePrefs.save();
                },
              ),
              _SwitchRow(
                label: t('CPU 光影兼容模式'),
                value: PerformancePrefs.cpuLighting.value,
                onChanged: (v) {
                  PerformancePrefs.cpuLighting.value = v;
                  PerformancePrefs.save();
                },
              ),
            ],
          ),
          const SizedBox(height: M.xs),
          Text(
            t('CPU 光影兼容模式会跳过 fragment shader，光影会变慢，但不会把 GPU shader 异常带进画布。'),
            style: T.caption.copyWith(color: C.disabled),
          ),
          const SizedBox(height: M.lg),
          Text(t('撤销步数'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          _Group(
            children: [
              for (final steps in const [20, 30, 60, 120])
                _ChoiceRow(
                  label: '$steps',
                  selected: PerformancePrefs.undoLimit.value == steps,
                  onTap: () {
                    PerformancePrefs.undoLimit.value = steps;
                    PerformancePrefs.save();
                  },
                ),
            ],
          ),
          const SizedBox(height: M.lg),
          Text(t('笔迹压缩'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          _Group(
            children: [
              for (final mode in StrokeCompression.values)
                _ChoiceRow(
                  label: t(mode.labelKey),
                  selected: PerformancePrefs.strokeCompression.value == mode,
                  onTap: () {
                    PerformancePrefs.strokeCompression.value = mode;
                    PerformancePrefs.save();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Expanded(child: Text(label, style: T.value)),
          PillSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ToolsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PerformancePrefs.fillGap,
        PerformancePrefs.sampleMerged,
      ]),
      builder: (context, _) => _Group(
        children: [
          _SwitchRow(
            label: t('吸管取合并色'),
            value: PerformancePrefs.sampleMerged.value,
            onChanged: (v) {
              PerformancePrefs.sampleMerged.value = v;
              PerformancePrefs.save();
            },
          ),
          _SwitchRow(
            label: t('油漆桶缝隙检测'),
            value: PerformancePrefs.fillGap.value,
            onChanged: (v) {
              PerformancePrefs.fillGap.value = v;
              PerformancePrefs.save();
            },
          ),
        ],
      ),
    );
  }
}

class _LayoutPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _Group(
      children: [
        for (final mode in LayoutMode.values)
          _ChoiceRow(
            label: t(mode.labelKey),
            selected: LayoutPrefs.mode.value == mode,
            onTap: () => LayoutPrefs.setMode(mode),
          ),
      ],
    );
  }
}

class _LanguagePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _Group(
      children: [
        for (final language in AppLanguage.values)
          _ChoiceRow(
            label: language.label,
            selected: I18n.current == language,
            onTap: () => I18n.setLanguage(language),
          ),
      ],
    );
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage();

  @override
  Widget build(BuildContext context) {
    final rows = <({String label, String value})>[
      (label: t('版本'), value: '$appVersion ($appBuild)'),
      (label: t('开发组织'), value: appOrganization),
      (label: t('开发者'), value: appDeveloper),
      (label: t('许可证'), value: appLicense),
      (label: t('网站'), value: appSite),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Group(
          children: [
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(rows[i].label, style: T.caption),
                    ),
                    Expanded(child: Text(rows[i].value, style: T.value)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: M.lg),
        Text(
          '© 2026 $appOrganization · Apache-2.0',
          style: T.micro.copyWith(color: C.disabled),
        ),
      ],
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: T.value.copyWith(
                  color: selected ? C.accent : C.ink,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              size: 20,
              color: selected ? C.accent : C.disabled,
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      decoration: BoxDecoration(
        color: C.chrome,
        border: Border(bottom: BorderSide(color: C.chromeHairline, width: 1)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: M.minTouch,
            height: M.minTouch,
            child: PressScale(
              onTap: onBack,
              child: Center(
                child: Icon(Icons.arrow_back, size: 22, color: C.onChrome),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(title, style: T.label.copyWith(color: C.onChrome)),
        ],
      ),
    );
  }
}
