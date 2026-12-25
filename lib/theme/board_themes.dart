import 'package:material_ui/material_ui.dart';

class BoardThemeConfig {
  final String id;
  final String nameHr;
  final String nameEn;
  final Color light;
  final Color dark;
  final Color highlightLight;
  final Color highlightDark;
  final Color selected;
  final Color coordLight;
  final Color coordDark;

  const BoardThemeConfig({
    required this.id,
    required this.nameHr,
    required this.nameEn,
    required this.light,
    required this.dark,
    required this.highlightLight,
    required this.highlightDark,
    required this.selected,
    required this.coordLight,
    required this.coordDark,
  });

  String label(bool hr) => hr ? nameHr : nameEn;

  static const List<BoardThemeConfig> all = [
    BoardThemeConfig(
      id: 'tournament_green',
      nameHr: 'Turnirska zelena',
      nameEn: 'Tournament Green',
      light: Color(0xFFEBECD0),
      dark: Color(0xFF739552),
      highlightLight: Color(0xFFF5F682),
      highlightDark: Color(0xFFB9CA43),
      selected: Color(0x99F6F669),
      coordLight: Color(0xFF739552),
      coordDark: Color(0xFFEBECD0),
    ),
    BoardThemeConfig(
      id: 'classic_wood',
      nameHr: 'Klasično drvo',
      nameEn: 'Classic Wood',
      light: Color(0xFFF0D9B5),
      dark: Color(0xFFB58863),
      highlightLight: Color(0xFFCDD26A),
      highlightDark: Color(0xFFAAA23A),
      selected: Color(0x99F4D35E),
      coordLight: Color(0xFF9C6F4D),
      coordDark: Color(0xFFF0D9B5),
    ),
    BoardThemeConfig(
      id: 'dark_slate',
      nameHr: 'Tamni škriljevac',
      nameEn: 'Dark Slate',
      light: Color(0xFF9AA5B1),
      dark: Color(0xFF475569),
      highlightLight: Color(0xFF7BB1B8),
      highlightDark: Color(0xFF3E7B85),
      selected: Color(0x9938BDF8),
      coordLight: Color(0xFF334155),
      coordDark: Color(0xFFCBD5E1),
    ),
    BoardThemeConfig(
      id: 'ocean_blue',
      nameHr: 'Oceansko plava',
      nameEn: 'Ocean Blue',
      light: Color(0xFFDEE3E6),
      dark: Color(0xFF5D8AA8),
      highlightLight: Color(0xFFA7D8F5),
      highlightDark: Color(0xFF4CA5D4),
      selected: Color(0x9938BDF8),
      coordLight: Color(0xFF4A7390),
      coordDark: Color(0xFFDEE3E6),
    ),
    BoardThemeConfig(
      id: 'midnight_emerald',
      nameHr: 'Ponoćna smaragdna',
      nameEn: 'Midnight Emerald',
      light: Color(0xFFC5D5CB),
      dark: Color(0xFF355E4B),
      highlightLight: Color(0xFFD5E68D),
      highlightDark: Color(0xFF5D8A58),
      selected: Color(0x99E9C46A),
      coordLight: Color(0xFF284839),
      coordDark: Color(0xFFC5D5CB),
    ),
    BoardThemeConfig(
      id: 'high_contrast',
      nameHr: 'Visoki kontrast',
      nameEn: 'High Contrast',
      light: Color(0xFFFFF59D),
      dark: Color(0xFF1A1A1A),
      highlightLight: Color(0xFF00E5FF),
      highlightDark: Color(0xFF00838F),
      selected: Color(0xBBFF6D00),
      coordLight: Color(0xFF000000),
      coordDark: Color(0xFFFFF59D),
    ),
  ];

  static BoardThemeConfig byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => all.first);
}

enum PieceStyle {
  cburnett,
  merida;

  String get folder => this == PieceStyle.cburnett ? 'cburnett' : 'merida';
  String label(bool hr) =>
      this == PieceStyle.cburnett ? 'Staunton' : (hr ? 'Merida (Turnir)' : 'Merida (Tournament)');

  static PieceStyle byId(String id) =>
      id == 'merida' ? PieceStyle.merida : PieceStyle.cburnett;
}
