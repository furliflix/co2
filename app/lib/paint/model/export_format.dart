import 'package:co2/i18n/i18n.dart';

enum ExportFormat { png, jpeg, tiff, svg }

extension ExportFormatInfo on ExportFormat {
  String get label => switch (this) {
        ExportFormat.png => 'PNG',
        ExportFormat.jpeg => 'JPEG',
        ExportFormat.tiff => 'TIFF',
        ExportFormat.svg => 'SVG',
      };

  String get extension => switch (this) {
        ExportFormat.png => 'png',
        ExportFormat.jpeg => 'jpg',
        ExportFormat.tiff => 'tif',
        ExportFormat.svg => 'svg',
      };

  String get mimeType => switch (this) {
        ExportFormat.png => 'image/png',
        ExportFormat.jpeg => 'image/jpeg',
        ExportFormat.tiff => 'image/tiff',
        ExportFormat.svg => 'image/svg+xml',
      };

  /// 一句话说明，用于导出面板。
  String get hint => switch (this) {
        ExportFormat.png => t('无损，带白底'),
        ExportFormat.jpeg => t('体积小，有损'),
        ExportFormat.tiff => t('无损，印前常用'),
        ExportFormat.svg => t('位图内嵌，非矢量化'),
      };
}
