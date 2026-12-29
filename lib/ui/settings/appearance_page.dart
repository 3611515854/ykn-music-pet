import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/pet_settings.dart';
import '../../state/settings_controller.dart';
import '../../theme/app_theme.dart';
import 'settings_widgets.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _AvatarCard(),
        SizedBox(height: 16),
        _SizeCard(),
      ],
    );
  }
}

class _AvatarCard extends StatelessWidget {
  const _AvatarCard();

  @override
  Widget build(BuildContext context) {
    final SettingsController controller = context.watch<SettingsController>();
    final PetSettings settings = controller.settings;
    final bool custom = settings.hasCustomAvatar;
    final bool busy = controller.avatarBusy;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.face_retouching_natural_rounded,
            title: '桌宠形象',
            subtitle: '默认形象是凑友希那；也可以换成你喜欢的透明 PNG 小人。',
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _AvatarPreview(settings: settings),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            custom ? '自定义形象' : '默认形象 · 凑友希那',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                              height: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _AvatarBadge(custom: custom),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      custom
                          ? '已自动裁剪多余透明边缘，当前宽高比 ${settings.avatarAspect.toStringAsFixed(2)}。'
                          : '原始立绘已去除透明边缘，唱歌时会围绕脚底向上放大。',
                      style: const TextStyle(
                        fontSize: 12.3,
                        color: AppColors.inkSoft,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: busy
                              ? null
                              : () => unawaited(controller.pickAvatar()),
                          style: tonalButtonStyle(),
                          icon: busy
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.lavenderDeep,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.upload_rounded, size: 17),
                          label: Text(busy ? '正在处理图片…' : '上传自定义小人'),
                        ),
                        OutlinedButton.icon(
                          onPressed: (!custom || busy)
                              ? null
                              : () => unawaited(controller.restoreDefaultAvatar()),
                          style: secondaryButtonStyle(),
                          icon: const Icon(Icons.restart_alt_rounded, size: 17),
                          label: const Text('恢复默认'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: <Widget>[
                        _RequirementChip(label: 'PNG · 透明背景'),
                        _RequirementChip(label: '尺寸 ≥ 256×256'),
                        _RequirementChip(label: '文件 ≤ 20 MB'),
                        _RequirementChip(label: '四角透明'),
                      ],
                    ),
                    if (controller.avatarError != null) ...<Widget>[
                      const SizedBox(height: 12),
                      NoticeBox.error(controller.avatarError!),
                    ] else if (controller.avatarNotice != null) ...<Widget>[
                      const SizedBox(height: 12),
                      NoticeBox.success(controller.avatarNotice!),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lavenderMist.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 15,
                    color: AppColors.gold,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '上传后会自动裁去四周多余的透明区域，并按比例缩放；桌宠的脚底位置保持不变。',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarPreview extends StatelessWidget {
  const _AvatarPreview({required this.settings});

  final PetSettings settings;

  @override
  Widget build(BuildContext context) {
    final bool custom = settings.hasCustomAvatar;
    final Widget builtin = Image.asset(
      PetSettings.builtinAvatarAsset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          const Icon(Icons.music_note_rounded, color: AppColors.lavender),
    );

    Widget preview = builtin;
    final String? path = settings.customAvatarPath;
    if (path != null) {
      final File file = File(path);
      if (file.existsSync()) {
        preview = Image.file(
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

    return Container(
      width: 148,
      height: 176,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8E0F0)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x105C4A82),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const CustomPaint(painter: _CheckerPainter()),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 28, 14, 10),
            child: preview,
          ),
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFEAE3F1)),
              ),
              child: Text(
                custom ? '自定义' : '默认',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: custom ? AppColors.goldDeep : AppColors.lavenderDeep,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint light = Paint()..color = const Color(0xFFF7F3FC);
    final Paint dark = Paint()..color = const Color(0xFFEFE9F7);
    canvas.drawRect(Offset.zero & size, light);
    const double cell = 11.0;
    final int cols = (size.width / cell).ceil();
    final int rows = (size.height / cell).ceil();
    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < cols; x++) {
        if ((x + y).isEven) continue;
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell, cell),
          dark,
        );
      }
    }
    // Soft fade at the bottom to ground the preview.
    final Paint fade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Colors.transparent,
          const Color(0xFFEDE7F6).withValues(alpha: 0.55),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, fade);
  }

  @override
  bool shouldRepaint(covariant _CheckerPainter oldDelegate) => false;
}

class _AvatarBadge extends StatelessWidget {
  const _AvatarBadge({required this.custom});

  final bool custom;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: custom ? AppColors.goldSoft : AppColors.lavenderSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        custom ? '自定义形象' : '内置默认',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: custom ? AppColors.goldDeep : AppColors.lavenderDeep,
        ),
      ),
    );
  }
}

class _RequirementChip extends StatelessWidget {
  const _RequirementChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F1E9),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFEFE8DC)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          height: 1.2,
          color: Color(0xFF887E6D),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SizeCard extends StatelessWidget {
  const _SizeCard();

  @override
  Widget build(BuildContext context) {
    final SettingsController controller = context.watch<SettingsController>();
    final int size = controller.settings.petSize;

    void setSize(int value) {
      unawaited(
        controller.updateSettings(
          controller.settings.copyWith(petSize: value),
        ),
      );
    }

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.aspect_ratio_rounded,
            title: '小人大小',
            subtitle: '设置站立时的基准身高；唱歌时最多会在当前大小上再放大 36%。',
            iconColor: AppColors.goldDeep,
            iconBackground: AppColors.goldSoft,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  '基准身高',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.lavenderMist,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE9E1F3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      '$size',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lavenderDeep,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Text(
                      'px',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          SoftSlider(
            value: size.toDouble(),
            min: PetSettings.minPetSize.toDouble(),
            max: PetSettings.maxPetSize.toDouble(),
            divisions: 28,
            onChanged: (double value) => setSize(value.round()),
            semanticFormatter: (double value) => '${value.round()} 像素',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: <Widget>[
                Text(
                  '小巧 · 140',
                  style: TextStyle(fontSize: 11.3, color: AppColors.inkFaint),
                ),
                Spacer(),
                Text(
                  '醒目 · 420',
                  style: TextStyle(fontSize: 11.3, color: AppColors.inkFaint),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _SizePresetChip(
                label: '小巧',
                value: 160,
                selected: size == 160,
                onTap: () => setSize(160),
              ),
              _SizePresetChip(
                label: '标准',
                value: 240,
                selected: size == 240,
                onTap: () => setSize(240),
              ),
              _SizePresetChip(
                label: '大气',
                value: 320,
                selected: size == 320,
                onTap: () => setSize(320),
              ),
              _SizePresetChip(
                label: '超大',
                value: 400,
                selected: size == 400,
                onTap: () => setSize(400),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SizePresetChip extends StatefulWidget {
  const _SizePresetChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SizePresetChip> createState() => _SizePresetChipState();
}

class _SizePresetChipState extends State<_SizePresetChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color background = widget.selected
        ? AppColors.lavenderSoft
        : _hovered
            ? AppColors.lavenderMist
            : Colors.white.withValues(alpha: 0.8);
    final Color borderColor = widget.selected
        ? AppColors.lavender.withValues(alpha: 0.45)
        : const Color(0xFFE8E1EF);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: widget.selected ? FontWeight.w800 : FontWeight.w600,
                  color: widget.selected ? AppColors.lavenderDeep : AppColors.inkSoft,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${widget.value}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: widget.selected ? AppColors.lavender : AppColors.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
