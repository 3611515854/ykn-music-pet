import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'settings_widgets.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _QuickStartCard(),
        SizedBox(height: 16),
        _AvatarRulesCard(),
        SizedBox(height: 16),
        _VoiceNoteCard(),
        SizedBox(height: 16),
        _PrivacyCard(),
      ],
    );
  }
}

class _QuickStartCard extends StatelessWidget {
  const _QuickStartCard();

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.auto_awesome_rounded,
            title: '三步开始使用',
            subtitle: '桌宠常驻桌面，不会打断你正在做的事。',
            iconColor: AppColors.goldDeep,
            iconBackground: AppColors.goldSoft,
          ),
          const SizedBox(height: 18),
          _StepRow(
            index: 1,
            title: '播放音乐',
            body: '用任意播放器播放歌曲。桌宠通过系统声音回环“听”正在播放的音乐，并跟着歌声放大、摇摆。',
          ),
          const SizedBox(height: 14),
          _StepRow(
            index: 2,
            title: '拖动与右键',
            body: '按住小人即可拖动；右键会滑出快捷按钮，可以打开设置、固定位置或切换鼠标穿透。',
          ),
          const SizedBox(height: 14),
          _StepRow(
            index: 3,
            title: '托盘常驻',
            body: '左键单击任务栏右下角的托盘图标打开设置；右键菜单可切换「固定位置」「鼠标穿透」或退出。',
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.title,
    required this.body,
  });

  final int index;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color(0xFF9078B9), Color(0xFF6B5594)],
            ),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$index',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.1,
            ),
          ),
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
                body,
                style: const TextStyle(
                  fontSize: 12.2,
                  color: AppColors.inkSoft,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AvatarRulesCard extends StatelessWidget {
  const _AvatarRulesCard();

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.image_outlined,
            title: '自定义形象要求',
            subtitle: '满足以下条件的透明 PNG 才能被用作桌宠形象。',
          ),
          const SizedBox(height: 14),
          const _RuleRow(text: 'PNG 格式，文件大小不超过 20 MB。'),
          const _RuleRow(text: '图片尺寸在 256×256 到 6000×6000 像素之间。'),
          const _RuleRow(text: '真正的透明背景：四个角都必须透明，且透明像素占比不少于 8%。'),
          const _RuleRow(text: '角色主体高度至少 128 像素，宽高比例在 0.2–3.0 之间。'),
          const _RuleRow(text: '上传后会自动裁掉多余的透明边缘并缩放（长边最大 1600 像素）。'),
          const SizedBox(height: 6),
          const NoticeBox.info(
            '建议选择完整的全身或半身角色立绘。桌宠的脚底会对齐窗口底部中心，所以请尽量保留角色底部轮廓。',
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.check_circle_rounded,
              size: 15,
              color: AppColors.lavenderMid,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.4,
                color: AppColors.inkSoft,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoiceNoteCard extends StatelessWidget {
  const _VoiceNoteCard();

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.graphic_eq_rounded,
            title: '关于人声识别',
            subtitle: '坦诚说明：这是轻量估算，而不是真正的 AI 人声分离。',
          ),
          const SizedBox(height: 14),
          const Text(
            '桌宠通过 Windows 的音频回环（WASAPI loopback）读取系统正在播放的声音，再结合人声频段能量、居中声像与响度起伏来估算“人声有多强”。'
            '它不会使用麦克风，也不会录音或上传任何声音。',
            style: TextStyle(
              fontSize: 12.4,
              color: AppColors.inkSoft,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            '因此，纯音乐、鼓点密集或人声明显偏在左侧/右侧的歌曲，桌宠的反应可能与你的听感不同。你可以在「桌面行为 → 声音与律动」中调整人声灵敏度，找到最舒服的反应幅度。',
            style: TextStyle(
              fontSize: 12.4,
              color: AppColors.inkSoft,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 12),
          const NoticeBox.info(
            '如果系统音量被静音或调得很低，回环采集到的信号也会变小，桌宠就不会明显放大。',
          ),
        ],
      ),
    );
  }
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard();

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.shield_outlined,
            title: '隐私与数据',
            subtitle: '一切都在你的电脑上完成。',
            iconColor: AppColors.success,
            iconBackground: AppColors.successSoft,
          ),
          const SizedBox(height: 14),
          const Text(
            '设置与自定义头像只保存在本机的应用数据目录中（settings.json 与 avatars 文件夹），应用不会联网、不会收集任何数据。'
            '之后每次启动都会自动恢复你上次保存的大小、位置和形象。',
            style: TextStyle(
              fontSize: 12.4,
              color: AppColors.inkSoft,
              height: 1.65,
            ),
          ),
        ],
      ),
    );
  }
}
