import 'package:flutter/material.dart';

import '../../models/audio_metrics.dart';
import '../../theme/app_theme.dart';

/// Soft rounded card used inside the settings content panel.
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A4B3B66),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Icon + title + subtitle header at the top of a card.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconColor = AppColors.lavenderDeep,
    this.iconBackground = AppColors.lavenderSoft,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color iconColor;
  final Color iconBackground;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  height: 1.3,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.3,
                    color: AppColors.inkSoft,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[
          const SizedBox(width: 12),
          trailing!,
        ],
      ],
    );
  }
}

/// Playful pill toggle matching the light lavender palette.
class SoftSwitch extends StatelessWidget {
  const SoftSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onChanged != null;
    return Semantics(
      button: true,
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onChanged!(!value) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 48,
            height: 28,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value
                  ? AppColors.lavender
                  : enabled
                      ? const Color(0xFFE3DDEB)
                      : const Color(0xFFEDE8F2),
              borderRadius: BorderRadius.circular(14),
              boxShadow: value
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x3375609E),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment:
                  value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Color(0x30000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lavender slider with a white thumb and no tick marks.
class SoftSlider extends StatelessWidget {
  const SoftSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.activeColor = AppColors.lavender,
    this.semanticFormatter,
  });

  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final Color activeColor;
  final String Function(double)? semanticFormatter;

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: activeColor,
        inactiveTrackColor: const Color(0xFFECE6F4),
        disabledActiveTrackColor: AppColors.lavender.withValues(alpha: 0.35),
        disabledInactiveTrackColor: const Color(0xFFF0ECF5),
        thumbColor: Colors.white,
        disabledThumbColor: Colors.white,
        overlayColor: activeColor.withValues(alpha: 0.12),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 9.5,
          elevation: 4,
          pressedElevation: 6,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
        trackShape: const RoundedRectSliderTrackShape(),
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
        semanticFormatterCallback: semanticFormatter,
      ),
    );
  }
}

/// Inline status message box (error, success, warning or info).
class NoticeBox extends StatelessWidget {
  const NoticeBox._({
    super.key,
    required this.message,
    required this.icon,
    required this.iconColor,
    required this.background,
    required this.border,
    required this.textColor,
  });

  const NoticeBox.error(String message, {Key? key})
      : this._(
          message: message,
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.rose,
          background: AppColors.roseSoft,
          border: const Color(0xFFF5D8DF),
          textColor: const Color(0xFF984459),
          key: key,
        );

  const NoticeBox.success(String message, {Key? key})
      : this._(
          message: message,
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.success,
          background: AppColors.successSoft,
          border: const Color(0xFFD4EADB),
          textColor: const Color(0xFF3B7C5A),
          key: key,
        );

  const NoticeBox.warning(String message, {Key? key})
      : this._(
          message: message,
          icon: Icons.info_outline_rounded,
          iconColor: AppColors.amber,
          background: AppColors.amberSoft,
          border: const Color(0xFFF0E0C2),
          textColor: const Color(0xFF8A6227),
          key: key,
        );

  const NoticeBox.info(String message, {Key? key})
      : this._(
          message: message,
          icon: Icons.tips_and_updates_outlined,
          iconColor: AppColors.lavenderDeep,
          background: AppColors.lavenderMist,
          border: const Color(0xFFE5DCF2),
          textColor: AppColors.lavenderDeep,
          key: key,
        );

  final String message;
  final IconData icon;
  final Color iconColor;
  final Color background;
  final Color border;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: textColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Palette + short label describing the current audio state.
class AudioTone {
  const AudioTone({
    required this.background,
    required this.foreground,
    required this.dot,
    required this.label,
  });

  final Color background;
  final Color foreground;
  final Color dot;
  final String label;
}

AudioTone audioToneFor(AudioMetrics metrics) {
  if (metrics.blockingError != null) {
    return const AudioTone(
      background: AppColors.roseSoft,
      foreground: Color(0xFFA64D61),
      dot: AppColors.rose,
      label: '暂时无法监听音频',
    );
  }
  if (!metrics.ready) {
    return const AudioTone(
      background: AppColors.amberSoft,
      foreground: Color(0xFF94692D),
      dot: AppColors.amber,
      label: '正在连接系统音频',
    );
  }
  if (metrics.playing) {
    return const AudioTone(
      background: AppColors.lavenderSoft,
      foreground: AppColors.lavenderDeep,
      dot: AppColors.lavender,
      label: '正在随歌声律动',
    );
  }
  return const AudioTone(
    background: AppColors.successSoft,
    foreground: Color(0xFF3F8060),
    dot: AppColors.success,
    label: '正在聆听系统音频',
  );
}

/// Compact audio-status pill shown in the settings header.
class AudioStatusPill extends StatelessWidget {
  const AudioStatusPill({super.key, required this.metrics});

  final AudioMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final AudioTone tone = audioToneFor(metrics);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tone.dot.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: tone.dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            tone.label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: tone.foreground,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Button styles
// -----------------------------------------------------------------------------

TextStyle _buttonTextStyle({double fontSize = 13.2}) => TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      fontFamily: 'Microsoft YaHei UI',
      fontFamilyFallback: kAppFontFallback,
      height: 1.2,
      letterSpacing: 0.1,
    );

ButtonStyle primaryButtonStyle({
  Color color = AppColors.lavender,
  Color? hoverColor,
  Color? pressedColor,
  EdgeInsetsGeometry padding =
      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
  double minHeight = 42,
  double radius = 14,
}) {
  final Color hover = hoverColor ?? const Color(0xFF695591);
  final Color pressed = pressedColor ?? AppColors.lavenderDeep;
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll<Size>(Size(0, minHeight)),
    padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(padding),
    foregroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.white.withValues(alpha: 0.78);
      }
      return Colors.white;
    }),
    iconColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.white.withValues(alpha: 0.78);
      }
      return Colors.white;
    }),
    backgroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return color.withValues(alpha: 0.42);
      }
      if (states.contains(WidgetState.pressed)) return pressed;
      if (states.contains(WidgetState.hovered)) return hover;
      return color;
    }),
    overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
    elevation: const WidgetStatePropertyAll<double>(0),
    shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
    shape: WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
    ),
    textStyle: WidgetStatePropertyAll<TextStyle>(_buttonTextStyle()),
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

ButtonStyle secondaryButtonStyle({
  EdgeInsetsGeometry padding =
      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
  double minHeight = 42,
  double radius = 14,
}) {
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll<Size>(Size(0, minHeight)),
    padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(padding),
    foregroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) return AppColors.inkFaint;
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.pressed)) {
        return AppColors.lavenderDeep;
      }
      return AppColors.inkSoft;
    }),
    iconColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) return AppColors.inkFaint;
      return states.contains(WidgetState.hovered)
          ? AppColors.lavenderDeep
          : AppColors.inkSoft;
    }),
    backgroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.white.withValues(alpha: 0.45);
      }
      if (states.contains(WidgetState.pressed)) return AppColors.lavenderSoft;
      if (states.contains(WidgetState.hovered)) return AppColors.lavenderMist;
      return Colors.white.withValues(alpha: 0.85);
    }),
    side: WidgetStateProperty.resolveWith<BorderSide>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return const BorderSide(color: AppColors.borderSoft);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.pressed)) {
        return const BorderSide(color: Color(0xFFD5C8E7));
      }
      return const BorderSide(color: Color(0xFFE7E0EE));
    }),
    overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
    elevation: const WidgetStatePropertyAll<double>(0),
    shape: WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
    ),
    textStyle: WidgetStatePropertyAll<TextStyle>(
      _buttonTextStyle().copyWith(fontWeight: FontWeight.w600),
    ),
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

ButtonStyle tonalButtonStyle({
  EdgeInsetsGeometry padding =
      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  double minHeight = 42,
  double radius = 14,
}) {
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll<Size>(Size(0, minHeight)),
    padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(padding),
    foregroundColor: WidgetStatePropertyAll<Color>(AppColors.lavenderDeep),
    iconColor: WidgetStatePropertyAll<Color>(AppColors.lavenderDeep),
    backgroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return AppColors.lavenderSoft.withValues(alpha: 0.55);
      }
      if (states.contains(WidgetState.pressed)) return const Color(0xFFE0D5F1);
      if (states.contains(WidgetState.hovered)) return const Color(0xFFE7DEF4);
      return AppColors.lavenderSoft;
    }),
    overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
    elevation: const WidgetStatePropertyAll<double>(0),
    shape: WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
    ),
    textStyle: WidgetStatePropertyAll<TextStyle>(_buttonTextStyle()),
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}
