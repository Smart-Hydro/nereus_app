import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Concepto → icono. Evita `Icons.*` sueltos y mezcla de estilos en Kilde.
abstract final class KildeIcons {
  static const IconData kanban = LucideIcons.columns3;
  static const IconData list = LucideIcons.list;
  static const IconData indicators = LucideIcons.chartColumn;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData map = LucideIcons.map;
  static const IconData agenda = LucideIcons.usersRound;
  static const IconData filter = LucideIcons.listFilter;
  static const IconData search = LucideIcons.search;
  static const IconData export = LucideIcons.download;
  static const IconData clear = LucideIcons.x;
  static const IconData overdue = LucideIcons.clockAlert;
  static const IconData noContact = LucideIcons.phoneOff;
  static const IconData contacted = LucideIcons.phoneCall;
  static const IconData requirement = LucideIcons.clipboardList;
  static const IconData converted = LucideIcons.circleCheck;
  static const IconData lost = LucideIcons.circleX;
  static const IconData priority = LucideIcons.flag;
  static const IconData owner = LucideIcons.user;
  static const IconData effects = LucideIcons.waves;
}
