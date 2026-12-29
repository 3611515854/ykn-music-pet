import 'package:flutter/material.dart';

import '../../models/pet_settings.dart';
import '../../theme/app_theme.dart';

/// The quick-action rail that slides out beside the pet on right click.
class PetRail extends StatelessWidget {
  const PetRail({
    super.key,
    required this.sideLeft,
    required this.settings,
    required this.onSettings,
    required this.onToggleLock,
    required this.onTogglePassthrough,
    required this.onDismiss,
  });

  final bool sideLeft;
  final PetSettings settings;
  final VoidCallback onSettings;
  final VoidCallback onToggleLock;
  final VoidCallback onTogglePassthrough;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final rail = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _RailButton(
          icon: Icons.settings_rounded,
          label: '设置',
          emphasized: true,
          active: false,
          onTap: onSettings,
        ),
        const SizedBox(height: 8),
        _RailButton(
          icon: settings.lockPosition
              ? Icons.lock_rounded
              : Icons.lock_open_rounded,
          label: settings.lockPosition ? '已固定' : '固定',
          emphasized: false,
          active: settings.lockPosition,
          onTap: onToggleLock,
        ),
        const SizedBox(height: 8),
        _RailButton(
          icon: Icons.mouse_rounded,
          label: '穿透',
          emphasized: false,
          active: settings.mousePassthrough,
          onTap: onTogglePassthrough,
        ),
      ],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDismiss,
      onSecondaryTap: onDismiss,
      child: Align(
        alignment: sideLeft ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: sideLeft ? 0 : 5, right: sideLeft ? 5 : 0),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 170),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double t, Widget? child) {
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset((sideLeft ? 1 : -1) * (1 - t) * 8, 0),
                  child: child,
                ),
              );
            },
            child: rail,
          ),
        ),
      ),
    );
  }
}

class _RailButton extends StatefulWidget {
  const _RailButton({
    required this.icon,
    required this.label,
    required this.emphasized,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool emphasized;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_RailButton> createState() => _RailButtonState();
}

class _RailButtonState extends State<_RailButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color foreground;
    final Gradient? gradient;
    final Color background;
    final Color border;
    if (widget.emphasized) {
      foreground = Colors.white;
      gradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF9078B9), Color(0xFF6B5594)],
      );
      background = Colors.transparent;
      border = Colors.transparent;
    } else if (widget.active) {
      foreground = AppColors.lavenderDeep;
      gradient = null;
      background = AppColors.lavenderSoft;
      border = AppColors.lavenderMid.withValues(alpha: 0.55);
    } else {
      foreground = AppColors.lavenderDeep;
      gradient = null;
      background = Colors.white.withValues(alpha: _hovered ? 0.98 : 0.90);
      border = const Color(0xFFE7DFF0);
    }

    final Widget content = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      width: 86,
      height: 34,
      decoration: BoxDecoration(
        gradient: gradient,
        color: gradient == null ? background : null,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: widget.emphasized
                ? const Color(0x40705A99)
                : const Color(0x14504A66),
            blurRadius: widget.emphasized ? 12 : 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(widget.icon, size: 15, color: foreground),
          const SizedBox(width: 4),
          Text(
            widget.label,
            style: TextStyle(
              color: foreground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.1,
              fontFamily: 'Microsoft YaHei UI',
              fontFamilyFallback: kAppFontFallback,
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _hovered ? 1.04 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: content,
          ),
        ),
      ),
    );
  }
}
