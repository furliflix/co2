import 'package:co2/ui_kit.dart';

import 'co2_colors.dart';

/// NVIDIA 体系里唯一的装饰件：卡片角上的 12×12 主色方块。
class CornerSquare extends StatelessWidget {
  const CornerSquare({super.key, this.size = 12});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: C.accent,
    );
  }
}
