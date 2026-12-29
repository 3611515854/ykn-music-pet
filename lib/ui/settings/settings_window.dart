import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../../models/pet_settings.dart';
import '../../state/settings_controller.dart';
import '../../theme/app_theme.dart';
import 'appearance_page.dart';
import 'behavior_page.dart';
import 'help_page.dart';
import 'settings_widgets.dart';

class _PageMeta {
  const _PageMeta({
    required this.title,
    required this.subtitle,
    required this.navLabel,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String navLabel;
  final IconData icon;
}

const List<_PageMeta> _pages = <_PageMeta>[
  _PageMeta(
    title: '外观与形象',
    subtitle: '调整桌宠的形象与大小，变化会立刻生效并自动保存。',
    navLabel: '外观与形象',
    icon: Icons.auto_awesome_mosaic_rounded,
  ),
  _PageMeta(
    title: '桌面行为',
    subtitle: '决定桌宠的位置、点击方式，以及它对音乐的反应灵敏度。',
    navLabel: '桌面行为',
    icon: Icons.tune_rounded,
  ),
  _PageMeta(
    title: '使用帮助',
    subtitle: '关于桌宠的玩法、形象要求和音频监听说明。',
    navLabel: '使用帮助',
    icon: Icons.menu_book_rounded,
  ),
];

/// Root widget of the settings window.
class SettingsApp extends StatelessWidget {
  const SettingsApp({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SettingsController>.value(
      value: controller,
      child: MaterialApp(
        title: '凑友希那 · 音乐桌宠 — 设置',
        debugShowCheckedModeBanner: false,
        theme: buildSettingsTheme(),
        home: const SettingsShell(),
      ),
    );
  }
}

class SettingsShell extends StatefulWidget {
  const SettingsShell({super.key});

  @override
  State<SettingsShell> createState() => _SettingsShellState();
}

class _SettingsShellState extends State<SettingsShell> {
  int _pageIndex = 0;
  final ScrollController _appearanceScroll = ScrollController();
  final ScrollController _behaviorScroll = ScrollController();
  final ScrollController _helpScroll = ScrollController();

  @override
  void dispose() {
    _appearanceScroll.dispose();
    _behaviorScroll.dispose();
    _helpScroll.dispose();
    super.dispose();
  }

  Future<void> _confirmReset() async {
    final controller = context.read<SettingsController>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x38271F3B),
      builder: (BuildContext dialogContext) => const _ResetDialog(),
    );
    if (confirmed == true) {
      await controller.resetAllSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SettingsController>();
    final _PageMeta meta = _pages[_pageIndex];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: <Widget>[
          _TitleBar(controller: controller),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.panel,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.border),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0F4B3B66),
                      blurRadius: 28,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: <Widget>[
                    _Sidebar(
                      controller: controller,
                      selectedIndex: _pageIndex,
                      onSelect: (int index) {
                        if (_pageIndex != index) {
                          setState(() => _pageIndex = index);
                        }
                      },
                    ),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(26, 22, 26, 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        meta.title,
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                          height: 1.25,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        meta.subtitle,
                                        style: const TextStyle(
                                          fontSize: 12.4,
                                          color: AppColors.inkSoft,
                                          height: 1.55,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: AudioStatusPill(
                                    metrics: controller.audio,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (controller.welcome &&
                              !controller.loading &&
                              controller.loadError == null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(26, 6, 26, 4),
                              child: _WelcomeBanner(
                                onDismiss: controller.dismissWelcome,
                              ),
                            ),
                          Expanded(child: _buildBody(controller)),
                          _Footer(
                            controller: controller,
                            onReset: _confirmReset,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(SettingsController controller) {
    if (controller.loading) {
      return const _CenteredState(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.lavender),
              ),
            ),
            SizedBox(height: 14),
            Text(
              '正在读取设置…',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSoft,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (controller.loadError != null) {
      return _CenteredState(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.roseSoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.link_off_rounded,
                  color: AppColors.rose,
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '无法读取桌宠设置',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                controller.loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.inkSoft,
                  height: 1.65,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => unawaited(controller.retryLoad()),
                style: primaryButtonStyle(),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('重试连接'),
              ),
            ],
          ),
        ),
      );
    }

    final List<Widget> pageWidgets = <Widget>[
      _ScrollPage(
        controller: _appearanceScroll,
        child: const AppearancePage(),
      ),
      _ScrollPage(
        controller: _behaviorScroll,
        child: const BehaviorPage(),
      ),
      _ScrollPage(
        controller: _helpScroll,
        child: const HelpPage(),
      ),
    ];

    return IndexedStack(index: _pageIndex, children: pageWidgets);
  }
}

class _CenteredState extends StatelessWidget {
  const _CenteredState({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    );
  }
}

class _ScrollPage extends StatelessWidget {
  const _ScrollPage({required this.controller, required this.child});

  final ScrollController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: controller,
      thickness: 7,
      radius: const Radius.circular(4),
      thumbVisibility: false,
      child: SingleChildScrollView(
        controller: controller,
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(26, 10, 26, 18),
        child: child,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Title bar
// -----------------------------------------------------------------------------

class _TitleBar extends StatelessWidget {
  const _TitleBar({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: Row(
        children: <Widget>[
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                unawaited(windowManager.startDragging());
              },
              child: Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[Color(0xFF9B84C4), Color(0xFF6B5594)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x33705A99),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.music_note_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 9),
                    const Text(
                      '凑友希那 · 音乐桌宠',
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        height: 1.2,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderSoft.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        '设置',
                        style: TextStyle(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lavenderDeep,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _TitleBarButton(
            icon: Icons.remove_rounded,
            tooltip: '最小化',
            onTap: () => unawaited(controller.minimizeWindow()),
          ),
          _TitleBarButton(
            icon: Icons.close_rounded,
            tooltip: '关闭',
            danger: true,
            onTap: () => unawaited(controller.closeWindow()),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

class _TitleBarButton extends StatefulWidget {
  const _TitleBarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  @override
  State<_TitleBarButton> createState() => _TitleBarButtonState();
}

class _TitleBarButtonState extends State<_TitleBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color background = _hovered
        ? (widget.danger ? const Color(0xFFF7E1E5) : const Color(0xFFECE6F2))
        : Colors.transparent;
    final Color foreground = _hovered && widget.danger
        ? const Color(0xFFB1455A)
        : _hovered
            ? AppColors.ink
            : AppColors.inkSoft;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: 42,
            height: 32,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 32,
                height: 28,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(widget.icon, size: 17, color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Sidebar
// -----------------------------------------------------------------------------

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.controller,
    required this.selectedIndex,
    required this.onSelect,
  });

  final SettingsController controller;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 222,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFFAF7F1), Color(0xFFF4EFE6)],
        ),
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: _ProfileCard(settings: controller.settings),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
            child: Row(
              children: <Widget>[
                const Text(
                  '设置',
                  style: TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w800,
                    color: AppColors.inkFaint,
                    letterSpacing: 1.6,
                    height: 1.2,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Container(height: 1, color: AppColors.border)),
              ],
            ),
          ),
          for (int i = 0; i < _pages.length; i++)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: _NavItem(
                icon: _pages[i].icon,
                label: _pages[i].navLabel,
                selected: selectedIndex == i,
                onTap: () => onSelect(i),
              ),
            ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: _SidebarTip(),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Text(
              'v1.0.0 · 本地运行，不上传数据',
              style: TextStyle(
                fontSize: 10.3,
                color: AppColors.inkFaint,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.settings});

  final PetSettings settings;

  Widget _avatar() {
    final Widget builtin = Image.asset(
      PetSettings.builtinAvatarAsset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          const Icon(Icons.music_note_rounded, color: AppColors.lavender),
    );
    final String? path = settings.customAvatarPath;
    if (path != null) {
      final File file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          key: ValueKey<String>(path),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder:
              (BuildContext context, Object error, StackTrace? stack) =>
                  builtin,
        );
      }
    }
    return builtin;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDE6DB)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D4B3B66),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 74,
            height: 74,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFFE3D5F5), Color(0xFFF4E3C4)],
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                color: Color(0xFFF7F2FA),
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: _avatar(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            '凑友希那',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            '音乐桌宠',
            style: TextStyle(
              fontSize: 11.3,
              color: AppColors.inkSoft,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            settings.hasCustomAvatar ? '当前：自定义形象' : '当前：默认形象',
            style: const TextStyle(
              fontSize: 10.4,
              color: AppColors.inkFaint,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bool selected = widget.selected;
    final Color background = selected
        ? Colors.white
        : _hovered
            ? Colors.white.withValues(alpha: 0.62)
            : Colors.transparent;
    final Color foreground =
        selected ? AppColors.lavenderDeep : AppColors.inkSoft;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFFE7DDF3) : Colors.transparent,
            ),
            boxShadow: selected
                ? const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x145B477F),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.lavenderSoft
                      : _hovered
                          ? AppColors.lavenderMist
                          : const Color(0xFFEFE9E0),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  widget.icon,
                  size: 16,
                  color: selected ? AppColors.lavenderDeep : AppColors.inkSoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: foreground,
                    height: 1.2,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: AppColors.lavenderMid,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarTip extends StatelessWidget {
  const _SidebarTip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFBF3E4), Color(0xFFF6EDF7)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEFE2D2)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 15,
                color: AppColors.goldDeep,
              ),
              SizedBox(width: 5),
              Text(
                '小贴士',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.goldDeep,
                  height: 1.2,
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text(
            '播放一首歌，看看桌宠跟着人声轻轻摇摆。右键桌宠可以随时呼出快捷按钮。',
            style: TextStyle(
              fontSize: 11.2,
              color: Color(0xFF7C6B58),
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Welcome banner
// -----------------------------------------------------------------------------

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[Color(0xFFF1EAFB), Color(0xFFFBF2E3)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6D9F2)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.waving_hand_rounded,
              size: 17,
              color: AppColors.goldDeep,
            ),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '欢迎使用凑友希那音乐桌宠',
                  style: TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    height: 1.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '播放任意音乐，她会跟着歌声放大和摇摆。右键桌宠可呼出快捷按钮；设置会自动保存。',
                  style: TextStyle(
                    fontSize: 11.6,
                    color: AppColors.inkSoft,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onDismiss,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.lavenderDeep,
              backgroundColor: Colors.white.withValues(alpha: 0.78),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Footer
// -----------------------------------------------------------------------------

class _Footer extends StatelessWidget {
  const _Footer({required this.controller, required this.onReset});

  final SettingsController controller;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final bool ready = !controller.loading && controller.loadError == null;
    final bool hasChanges = ready && controller.settings != PetSettings.defaults;

    Widget status;
    if (controller.saving) {
      status = const _FooterStatus(
        icon: SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
            strokeWidth: 1.8,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.lavender),
          ),
        ),
        text: '正在保存…',
        color: AppColors.inkSoft,
      );
    } else if (controller.saveError) {
      status = const _FooterStatus(
        icon: Icon(
          Icons.error_outline_rounded,
          size: 14,
          color: AppColors.rose,
        ),
        text: '保存失败，请检查后重试',
        color: AppColors.rose,
      );
    } else if (controller.savedAt != null) {
      final DateTime time = controller.savedAt!.toLocal();
      final String hh = time.hour.toString().padLeft(2, '0');
      final String mm = time.minute.toString().padLeft(2, '0');
      status = _FooterStatus(
        icon: const Icon(
          Icons.check_circle_rounded,
          size: 14,
          color: AppColors.success,
        ),
        text: '已自动保存 · $hh:$mm',
        color: const Color(0xFF4C8A68),
      );
    } else {
      status = const _FooterStatus(
        icon: Icon(
          Icons.cloud_done_outlined,
          size: 14,
          color: AppColors.inkFaint,
        ),
        text: '所有更改都会即时生效并自动保存',
        color: AppColors.inkFaint,
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(26, 11, 24, 13),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.borderSoft)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: KeyedSubtree(
                  key: ValueKey<String>(
                    '${controller.saving}-${controller.saveError}-'
                    '${controller.savedAt?.millisecondsSinceEpoch}',
                  ),
                  child: status,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: ready ? onReset : null,
            style: secondaryButtonStyle(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              minHeight: 38,
              radius: 12,
            ),
            icon: const Icon(Icons.restart_alt_rounded, size: 16),
            label: const Text('恢复默认'),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: hasChanges ? '设置已自动保存，可以放心关闭' : '关闭设置窗口',
            waitDuration: const Duration(milliseconds: 600),
            child: FilledButton(
              onPressed: () => unawaited(controller.closeWindow()),
              style: primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 10,
                ),
                minHeight: 38,
                radius: 12,
              ),
              child: const Text('完成'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterStatus extends StatelessWidget {
  const _FooterStatus({
    required this.icon,
    required this.text,
    required this.color,
  });

  final Widget icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        icon,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Reset confirmation dialog
// -----------------------------------------------------------------------------

class _ResetDialog extends StatelessWidget {
  const _ResetDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        width: 400,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x33271F3B),
              blurRadius: 40,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.goldSoft,
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.restart_alt_rounded,
                color: AppColors.goldDeep,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '恢复默认设置？',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '小人大小、固定位置、鼠标穿透、人声灵敏度、形象都会恢复为初始状态。已上传的自定义形象文件也会被移除。',
              style: TextStyle(
                fontSize: 12.4,
                color: AppColors.inkSoft,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: secondaryButtonStyle(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    minHeight: 38,
                    radius: 12,
                  ),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: primaryButtonStyle(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    minHeight: 38,
                    radius: 12,
                  ),
                  child: const Text('恢复默认'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
