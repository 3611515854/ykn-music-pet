import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/audio_metrics.dart';
import '../../state/settings_controller.dart';
import '../../theme/app_theme.dart';
import 'settings_widgets.dart';

class BehaviorPage extends StatelessWidget {
  const BehaviorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PositionCard(),
        SizedBox(height: 16),
        _AudioCard(),
      ],
    );
  }
}

class _PositionCard extends StatelessWidget {
  const _PositionCard();

  @override
  Widget build(BuildContext context) {
    final SettingsController controller = context.watch<SettingsController>();
    final bool locked = controller.settings.lockPosition;
    final bool passthrough = controller.settings.mousePassthrough;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.open_with_rounded,
            title: '位置与点击',
            subtitle: '决定桌宠如何响应拖动和鼠标点击。',
          ),
          const SizedBox(height: 16),
          _ToggleRow(
            icon: Icons.push_pin_rounded,
            iconColor: AppColors.lavenderDeep,
            iconBackground: AppColors.lavenderSoft,
            title: '固定位置',
            subtitle: '开启后桌宠会停在当前位置，不能再被拖动。',
            trailing: SoftSwitch(
              value: locked,
              semanticLabel: '固定位置',
              onChanged: (bool value) => unawaited(
                controller.updateSettings(
                  controller.settings.copyWith(lockPosition: value),
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1, color: AppColors.borderSoft),
          ),
          _ToggleRow(
            icon: Icons.mouse_rounded,
            iconColor: AppColors.goldDeep,
            iconBackground: AppColors.goldSoft,
            title: '鼠标穿透',
            subtitle: '开启后点击会直接穿过桌宠；可在任务栏右下角的托盘图标上右键恢复。',
            trailing: SoftSwitch(
              value: passthrough,
              semanticLabel: '鼠标穿透',
              onChanged: (bool value) => unawaited(
                controller.updateSettings(
                  controller.settings.copyWith(mousePassthrough: value),
                ),
              ),
            ),
          ),
          if (passthrough) ...<Widget>[
            const SizedBox(height: 12),
            const NoticeBox.warning(
              '已开启鼠标穿透：现在无法右键桌宠。请右键任务栏右下角的托盘图标，选择「关闭鼠标穿透」恢复，或左键单击托盘图标打开此窗口。',
            ),
          ],
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.2,
                  color: AppColors.inkSoft,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: trailing,
        ),
      ],
    );
  }
}

class _AudioCard extends StatelessWidget {
  const _AudioCard();

  @override
  Widget build(BuildContext context) {
    final SettingsController controller = context.watch<SettingsController>();
    final AudioMetrics metrics = controller.audio;
    final AudioTone tone = audioToneFor(metrics);
    final double sensitivity = controller.settings.sensitivity;

    void setSensitivity(double value) {
      unawaited(
        controller.updateSettings(
          controller.settings
              .copyWith(sensitivity: (value * 10).round() / 10.0),
        ),
      );
    }

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.graphic_eq_rounded,
            title: '声音与律动',
            subtitle: '跟随电脑正在播放的音乐起伏，无需麦克风。',
            iconColor: AppColors.lavenderDeep,
            iconBackground: AppColors.lavenderSoft,
          ),
          const SizedBox(height: 16),
          _AudioStatusPanel(metrics: metrics, tone: tone),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              const Text(
                '人声灵敏度',
                style: TextStyle(
                  fontSize: 13.3,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.lavenderMist,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE9E1F3)),
                ),
                child: Text(
                  '${sensitivity.toStringAsFixed(1)}×',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.lavenderDeep,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          const Text(
            '数值越高，轻声哼唱也会让桌宠更明显地放大。',
            style: TextStyle(
              fontSize: 12.1,
              color: AppColors.inkSoft,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 2),
          SoftSlider(
            value: sensitivity,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            onChanged: setSensitivity,
            semanticFormatter: (double value) =>
                '${value.toStringAsFixed(1)} 倍',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: <Widget>[
                Text(
                  '更克制 · 0.5×',
                  style: TextStyle(fontSize: 11.3, color: AppColors.inkFaint),
                ),
                Spacer(),
                Text(
                  '更灵敏 · 2.0×',
                  style: TextStyle(fontSize: 11.3, color: AppColors.inkFaint),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppColors.inkFaint,
                ),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  '通过人声频段、居中声像与响度起伏做轻量估算，并非真正的歌词或人声分离；纯音乐与不同编曲的反应会有所差异。',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkFaint,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AudioStatusPanel extends StatelessWidget {
  const _AudioStatusPanel({required this.metrics, required this.tone});

  final AudioMetrics metrics;
  final AudioTone tone;

  String get _detail {
    if (metrics.blockingError != null) return metrics.blockingError!;
    if (!metrics.ready) {
      return metrics.error.isEmpty ? '正在准备系统音频回环…' : metrics.error;
    }
    final String device = metrics.device.trim();
    if (device.isEmpty) return '等待音乐播放';
    return '输出设备：$device';
  }

  String get _sampleRateLabel {
    final int rate = metrics.sampleRate;
    if (rate <= 0) return '';
    if (rate % 1000 == 0) return '${rate ~/ 1000} kHz';
    return '${(rate / 1000).toStringAsFixed(1)} kHz';
  }

  @override
  Widget build(BuildContext context) {
    final String rate = _sampleRateLabel;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8F4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: tone.dot,
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: tone.dot.withValues(alpha: 0.35),
                      blurRadius: 5,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tone.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: tone.foreground,
                    height: 1.3,
                  ),
                ),
              ),
              if (rate.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFEDE7DF)),
                  ),
                  child: Text(
                    rate,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkFaint,
                      height: 1.2,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            _detail,
            style: TextStyle(
              fontSize: 11.8,
              height: 1.5,
              color: metrics.blockingError != null
                  ? const Color(0xFFA64D61)
                  : AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 12),
          _MeterRow(
            label: '人声反应',
            value: metrics.vocal,
            colors: const <Color>[Color(0xFF9B84C4), AppColors.lavender],
          ),
          const SizedBox(height: 8),
          _MeterRow(
            label: '整体音量',
            value: metrics.level,
            colors: const <Color>[Color(0xFFE8C97F), AppColors.gold],
          ),
        ],
      ),
    );
  }
}

class _MeterRow extends StatelessWidget {
  const _MeterRow({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final double value;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final double clamped = value.clamp(0.0, 1.0).toDouble();
    return Row(
      children: <Widget>[
        SizedBox(
          width: 54,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.inkSoft,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 8,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return Stack(
                    children: <Widget>[
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0xFFECE6F4)),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOut,
                        width: constraints.maxWidth *
                            (clamped < 0.012 ? 0.012 : clamped),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: colors),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 34,
          child: Text(
            '${(clamped * 100).round()}%',
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.inkFaint,
            ),
          ),
        ),
      ],
    );
  }
}
