import 'dart:ui';

/// CO2 调色板。数值与 DESIGN-CO2.md 的 colors 段一一对应。
abstract final class C {
  // 表面：按明度递进分层，越"远"越暗
  static const ground = Color(0xFF121214); // 画布外的工作台
  static const panel = Color(0xFF1C1C1E); // 顶栏、底栏、常驻面板
  static const raised = Color(0xFF272729); // 浮层、弹出菜单、sheet
  static const pressed = Color(0xFF2A2A2C); // 按下态
  static const field = Color(0xFF3A3A3C); // 滑杆轨道、输入框

  // 文字
  static const ink = Color(0xFFF5F5F7);
  static const body = Color(0xFFE8E8ED);
  static const muted = Color(0xFFA1A1A6);
  static const disabled = Color(0xFF6E6E73);

  // 强调：深色表面专用（原文档 primary-on-dark）
  static const accent = Color(0xFF2997FF);
  static const accentPressed = Color(0xFF0071E3);

  // 线条
  static const hairline = Color(0xFF3A3A3C);
  static const hairlineSoft = Color(0xFF2C2C2E);

  // 语义：仅用于破坏性动作
  static const danger = Color(0xFFFF453A);

  // 作品
  static const paper = Color(0xFFFFFFFF);
  static const checkerA = Color(0xFF2C2C2E);
  static const checkerB = Color(0xFF232325);

  static const scrim = Color(0x8A000000);

  /// 画笔颜色的起点：中性深墨，不作任何品牌倾向。
  static const inkDefault = Color(0xFF1D1D1F);
}
