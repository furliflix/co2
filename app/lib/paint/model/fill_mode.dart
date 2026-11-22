import 'package:co2/i18n/i18n.dart';

enum FillMode { solid, linear, radial }

extension FillModeLabel on FillMode {
  String get label => switch (this) {
        FillMode.solid => t('单色'),
        FillMode.linear => t('线性'),
        FillMode.radial => t('径向'),
      };

  bool get isGradient => this != FillMode.solid;
}
