import 'package:material_ui/material_ui.dart';

import '../../design/appearance.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import 'co2_chip.dart';

Future<void> showAppearanceSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _AppearanceSheet(),
  );
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Appearance.mode,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('外观', style: T.title),
            const SizedBox(height: M.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mode in AppearanceMode.values)
                  Co2Chip(
                    label: mode.label,
                    active: Appearance.mode.value == mode,
                    onTap: () {
                      Appearance.setMode(mode);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
            const SizedBox(height: M.sm),
            Text(
              '深色模式下字阶会收回 2%、字距略松一点，浅色底上看着才一样大。',
              style: T.caption,
            ),
          ],
        ),
      ),
    );
  }
}
