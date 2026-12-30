import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WallpaperThemeSpec {
  final String id;
  final String label;
  final Color swatch;
  final Color wall1;
  final Color wall2;
  final Color overlay;
  final Color spine;
  final Color spineInk;
  final Color rivet;
  final Color paper;
  final Color paperStack1;
  final Color paperStack2;
  final Color rule;
  final Color ink;
  final Color inkMuted;
  final Color accent;
  final Color auspicious;
  final String? zodiacSlug;

  const WallpaperThemeSpec({
    required this.id,
    required this.label,
    required this.swatch,
    required this.wall1,
    required this.wall2,
    required this.overlay,
    required this.spine,
    required this.spineInk,
    required this.rivet,
    required this.paper,
    required this.paperStack1,
    required this.paperStack2,
    required this.rule,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.auspicious,
    this.zodiacSlug,
  });

  bool get isZodiac => zodiacSlug != null;

  static WallpaperThemeSpec _zodiac(String id, String label, String slug) =>
      WallpaperThemeSpec(
        id: id,
        label: label,
        swatch: const Color(0xFF5A0B0C),
        wall1: const Color(0xFF450506),
        wall2: const Color(0xFF280203),
        overlay: const Color(0xFFFBF4E6),
        spine: const Color(0xFF8F2622),
        spineInk: const Color(0xFFFBF4E6),
        rivet: const Color(0xFFD8B572),
        paper: const Color(0xFFFDFAF2),
        paperStack1: const Color(0xFFF2EAD8),
        paperStack2: const Color(0xFFE6DAC2),
        rule: const Color(0xFFD9CCB4),
        ink: const Color(0xFF272019),
        inkMuted: const Color(0xFF6E6253),
        accent: const Color(0xFFA62622),
        auspicious: const Color(0xFF8B5A1E),
        zodiacSlug: slug,
      );

  static const List<WallpaperThemeSpec> colors = [
    WallpaperThemeSpec(
      id: 'giay_do',
      label: 'Giấy dó kem',
      swatch: Color(0xFFEBE1CE),
      wall1: Color(0xFFEFE7D8),
      wall2: Color(0xFFE3D6C0),
      overlay: Color(0xFF332A21),
      spine: Color(0xFF8F2622),
      spineInk: Color(0xFFFBF4E6),
      rivet: Color(0xFFD8B572),
      paper: Color(0xFFFDFAF2),
      paperStack1: Color(0xFFF2EAD8),
      paperStack2: Color(0xFFE6DAC2),
      rule: Color(0xFFD9CCB4),
      ink: Color(0xFF272019),
      inkMuted: Color(0xFF6E6253),
      accent: Color(0xFFA62622),
      auspicious: Color(0xFF8B5A1E),
    ),
    WallpaperThemeSpec(
      id: 'men_ngoc',
      label: 'Men ngọc dịu',
      swatch: Color(0xFFD5E4DC),
      wall1: Color(0xFFE4EDE8),
      wall2: Color(0xFFCEDFD6),
      overlay: Color(0xFF1D352D),
      spine: Color(0xFF26594C),
      spineInk: Color(0xFFF1F8F4),
      rivet: Color(0xFFC9B583),
      paper: Color(0xFFF9FCFB),
      paperStack1: Color(0xFFEAF2EE),
      paperStack2: Color(0xFFD8E6DF),
      rule: Color(0xFFC5D8CF),
      ink: Color(0xFF1A2E27),
      inkMuted: Color(0xFF557066),
      accent: Color(0xFF21594B),
      auspicious: Color(0xFF2D6A4F),
    ),
    WallpaperThemeSpec(
      id: 'muc_tau',
      label: 'Mực tàu đêm',
      swatch: Color(0xFF1B1E26),
      wall1: Color(0xFF16181E),
      wall2: Color(0xFF0F1116),
      overlay: Color(0xFFE6E4DE),
      spine: Color(0xFF7B232A),
      spineInk: Color(0xFFF6EBE8),
      rivet: Color(0xFFC6A15B),
      paper: Color(0xFF1E2129),
      paperStack1: Color(0xFF272B35),
      paperStack2: Color(0xFF171920),
      rule: Color(0xFF343946),
      ink: Color(0xFFEBE8E0),
      inkMuted: Color(0xFF989BA6),
      accent: Color(0xFFE0625C),
      auspicious: Color(0xFFD4A459),
    ),
    WallpaperThemeSpec(
      id: 'phan_dao',
      label: 'Phấn đào nhạt',
      swatch: Color(0xFFEDD6CE),
      wall1: Color(0xFFF4E6E1),
      wall2: Color(0xFFE6CFC7),
      overlay: Color(0xFF3F2625),
      spine: Color(0xFF9C333F),
      spineInk: Color(0xFFFDF3F4),
      rivet: Color(0xFFDEC089),
      paper: Color(0xFFFFFCFA),
      paperStack1: Color(0xFFF4E7E3),
      paperStack2: Color(0xFFE7D5CF),
      rule: Color(0xFFDFC8C0),
      ink: Color(0xFF352020),
      inkMuted: Color(0xFF785B59),
      accent: Color(0xFFA63240),
      auspicious: Color(0xFF8E4B2A),
    ),
  ];

  static final List<WallpaperThemeSpec> zodiacs = [
    _zodiac('con_giap_ty', 'Tý', 'ty'),
    _zodiac('con_giap_suu', 'Sửu', 'suu'),
    _zodiac('con_giap_dan', 'Dần', 'dan'),
    _zodiac('con_giap_mao', 'Mão', 'mao'),
    _zodiac('con_giap_thin', 'Thìn', 'thin'),
    _zodiac('con_giap_ti', 'Tỵ', 'ti'),
    _zodiac('con_giap_ngo', 'Ngọ', 'ngo'),
    _zodiac('con_giap_mui', 'Mùi', 'mui'),
    _zodiac('con_giap_than', 'Thân', 'than'),
    _zodiac('con_giap_dau', 'Dậu', 'dau'),
    _zodiac('con_giap_tuat', 'Tuất', 'tuat'),
    _zodiac('con_giap_hoi', 'Hợi', 'hoi'),
  ];

  static final List<WallpaperThemeSpec> all = [...colors, ...zodiacs];

  static WallpaperThemeSpec byId(String id) {
    for (final spec in all) {
      if (spec.id == id) return spec;
    }
    return colors.first;
  }
}

class WallpaperConfig {
  static const double minCenterX = 0.16;
  static const double maxCenterX = 0.84;
  static const double defaultCenterX = 0.50;

  static const double minCenterY = 0.22;
  static const double maxCenterY = 0.82;
  static const double defaultCenterY = 0.55;

  static const double minScale = 0.50;
  static const double maxScale = 1.25;
  static const double defaultScale = 0.80;

  static const String defaultThemeId = 'giay_do';

  final String themeId;
  final double centerX;
  final double centerY;
  final double scale;

  const WallpaperConfig({
    this.themeId = defaultThemeId,
    this.centerX = defaultCenterX,
    this.centerY = defaultCenterY,
    this.scale = defaultScale,
  });

  static double _clampFinite(double value, double min, double max, double fallback) {
    if (!value.isFinite) return fallback;
    return value.clamp(min, max).toDouble();
  }

  factory WallpaperConfig.clamped({
    String? themeId,
    double? centerX,
    double? centerY,
    double? scale,
  }) {
    final safeThemeId = WallpaperThemeSpec.byId(themeId ?? defaultThemeId).id;
    return WallpaperConfig(
      themeId: safeThemeId,
      centerX: _clampFinite(
          centerX ?? defaultCenterX, minCenterX, maxCenterX, defaultCenterX),
      centerY: _clampFinite(
          centerY ?? defaultCenterY, minCenterY, maxCenterY, defaultCenterY),
      scale: _clampFinite(scale ?? defaultScale, minScale, maxScale, defaultScale),
    );
  }

  WallpaperThemeSpec get theme => WallpaperThemeSpec.byId(themeId);

  WallpaperConfig copyWith({
    String? themeId,
    double? centerX,
    double? centerY,
    double? scale,
  }) {
    return WallpaperConfig.clamped(
      themeId: themeId ?? this.themeId,
      centerX: centerX ?? this.centerX,
      centerY: centerY ?? this.centerY,
      scale: scale ?? this.scale,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeId': themeId,
        'centerX': centerX,
        'centerY': centerY,
        'scale': scale,
      };

  factory WallpaperConfig.fromJson(Map<String, dynamic> json) {
    return WallpaperConfig.clamped(
      themeId: json['themeId'] as String?,
      centerX: (json['centerX'] as num?)?.toDouble(),
      centerY: (json['centerY'] as num?)?.toDouble(),
      scale: (json['scale'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WallpaperConfig &&
      other.themeId == themeId &&
      other.centerX == centerX &&
      other.centerY == centerY &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(themeId, centerX, centerY, scale);
}

class WallpaperSettings {
  static const String _kThemeId = 'wallpaper_theme_id';
  static const String _kCenterX = 'wallpaper_center_x';
  static const String _kCenterY = 'wallpaper_center_y';
  static const String _kScale = 'wallpaper_scale';

  static Future<WallpaperConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    return WallpaperConfig.clamped(
      themeId: prefs.getString(_kThemeId),
      centerX: prefs.getDouble(_kCenterX),
      centerY: prefs.getDouble(_kCenterY),
      scale: prefs.getDouble(_kScale),
    );
  }

  static Future<void> save(WallpaperConfig config) async {
    final safe = WallpaperConfig.clamped(
      themeId: config.themeId,
      centerX: config.centerX,
      centerY: config.centerY,
      scale: config.scale,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeId, safe.themeId);
    await prefs.setDouble(_kCenterX, safe.centerX);
    await prefs.setDouble(_kCenterY, safe.centerY);
    await prefs.setDouble(_kScale, safe.scale);
  }
}
