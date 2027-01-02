import 'package:flutter/material.dart';

// Server-driven UI: السيرفر يبعت الثيم (عادي/كريسماس/رمضان) والبانر
// والألوان والزينة، والتطبيق يعرضها من غير تحديث APK.
// الافتراضي دائمًا الثيم العادي البسيط لحد ما السيرفر يقول غير كده.
class ServerUiTheme {
  final String mode; // normal | auto | christmas | ramadan (اختيار الأدمن)
  final String theme; // الثيم الفعلي المعروض
  final String name;
  final Color primary;
  final Color deep;
  final Color accent;
  final Color background;
  final Color surface;
  final Color soft;
  final String bannerBadge;
  final String bannerTitle;
  final String bannerSubtitle;
  final String bannerAction;
  final List<String> decorations;

  const ServerUiTheme({
    required this.mode,
    required this.theme,
    required this.name,
    required this.primary,
    required this.deep,
    required this.accent,
    required this.background,
    required this.surface,
    required this.soft,
    required this.bannerBadge,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.bannerAction,
    required this.decorations,
  });

  bool get isSeasonal => theme == 'christmas' || theme == 'ramadan';

  static const normal = ServerUiTheme(
    mode: 'normal',
    theme: 'normal',
    name: 'العادي',
    primary: Color(0xFF0B6B45),
    deep: Color(0xFF06402B),
    accent: Color(0xFFC79A3B),
    background: Color(0xFFFBF6EA),
    surface: Colors.white,
    soft: Color(0xFFDFF0E4),
    bannerBadge: 'أشمون في جيبك',
    bannerTitle: 'محلات وخدمات أشمون في مكان واحد',
    bannerSubtitle: 'اطلب وتابع طلبك لحد باب البيت',
    bannerAction: 'اطلب دلوقتي',
    decorations: [],
  );

  static Color _color(dynamic value, Color fallback) {
    final raw = value?.toString().replaceAll('#', '').trim() ?? '';
    if (raw.length != 6) return fallback;
    final parsed = int.tryParse(raw, radix: 16);
    return parsed == null ? fallback : Color(0xFF000000 | parsed);
  }

  factory ServerUiTheme.fromJson(Map<String, dynamic> json) {
    final colors = (json['colors'] as Map?)?.cast<String, dynamic>() ?? {};
    final banner = (json['banner'] as Map?)?.cast<String, dynamic>() ?? {};
    String text(dynamic v, String fallback) =>
        (v?.toString().trim().isNotEmpty ?? false) ? v.toString().trim() : fallback;
    return ServerUiTheme(
      mode: text(json['mode'], 'normal'),
      theme: text(json['theme'] ?? json['id'], 'normal'),
      name: text(json['name'], normal.name),
      primary: _color(colors['primary'], normal.primary),
      deep: _color(colors['deep'], normal.deep),
      accent: _color(colors['accent'], normal.accent),
      background: _color(colors['background'], normal.background),
      surface: _color(colors['surface'], normal.surface),
      soft: _color(colors['soft'], normal.soft),
      bannerBadge: text(banner['badge'], normal.bannerBadge),
      bannerTitle: text(banner['title'], normal.bannerTitle),
      bannerSubtitle: text(banner['subtitle'], normal.bannerSubtitle),
      bannerAction: text(banner['action'], normal.bannerAction),
      decorations: ((json['decorations'] ?? []) as List)
          .map((e) => e.toString())
          .toList(),
    );
  }
}

// زينة موسمية خفيفة فوق الشاشات (ثلج/شجرة أو هلال/فانوس) من غير ما
// تعطل اللمس أو تزحم الشاشة. العادي: مفيش حاجة خالص.
class SeasonalDecorations extends StatelessWidget {
  final ServerUiTheme theme;
  const SeasonalDecorations({super.key, required this.theme});

  IconData? _icon(String key) => switch (key) {
        'snow' => Icons.ac_unit_rounded,
        'tree' => Icons.park_rounded,
        'star' => Icons.star_rounded,
        'gift' => Icons.card_giftcard_rounded,
        'crescent' => Icons.nightlight_round,
        'lantern' => Icons.lightbulb_outline_rounded,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    if (!theme.isSeasonal || theme.decorations.isEmpty) {
      return const SizedBox.shrink();
    }
    final icons = theme.decorations.map(_icon).whereType<IconData>().toList();
    if (icons.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < icons.length; i++)
                  Icon(icons[i],
                      size: i.isEven ? 17 : 13,
                      color: theme.accent.withValues(alpha: 0.55)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
