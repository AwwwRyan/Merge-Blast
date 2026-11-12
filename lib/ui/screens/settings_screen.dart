import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/profile_controller.dart';
import '../../state/providers.dart';
import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final consent = ref.watch(consentServiceProvider);

    return ScreenFrame(
      builder: (context, d) => ListView(
        children: [
          ScreenHeader(title: 'Settings', d: d),
          SizedBox(height: d(24)),
          _Group(
            d: d,
            children: [
              _ToggleRow(
                d: d,
                icon: Icons.volume_up_rounded,
                label: 'Sound effects',
                value: settings.sound,
                onChanged: ctrl.setSound,
              ),
              _ToggleRow(
                d: d,
                icon: Icons.music_note_rounded,
                label: 'Music',
                value: settings.music,
                onChanged: ctrl.setMusic,
              ),
              _ToggleRow(
                d: d,
                icon: Icons.vibration_rounded,
                label: 'Haptics',
                value: settings.haptics,
                onChanged: ctrl.setHaptics,
              ),
            ],
          ),
          SizedBox(height: d(16)),
          _Group(
            d: d,
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: consent.privacyOptionsRequired,
                builder: (context, required, _) => _LinkRow(
                  d: d,
                  icon: Icons.privacy_tip_rounded,
                  label: 'Privacy options',
                  subtitle: required
                      ? 'Change your ad consent choices'
                      : 'Not required in your region',
                  onTap: required ? consent.showPrivacyOptionsForm : null,
                ),
              ),
              _LinkRow(
                d: d,
                icon: Icons.description_rounded,
                label: 'Open-source licenses',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Merge Blast',
                ),
              ),
            ],
          ),
          SizedBox(height: d(24)),
          Center(
            child: Text(
              'Merge Blast',
              style: fredoka(
                d(13),
                weight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.d, required this.children});
  final Dims d;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(d(20)),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              color: AppColors.surface2,
              indent: d(16),
              endIndent: d(16),
            ),
          children[i],
        ],
      ],
    ),
  );
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.d,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Dims d;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: d.touch(64)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: d(16)),
          child: Row(
            children: [
              Icon(icon, size: d(22), color: AppColors.text),
              SizedBox(width: d(14)),
              Expanded(
                child: Text(
                  label,
                  style: fredoka(d(17), weight: FontWeight.w600),
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: AppColors.tileText,
                activeTrackColor: AppColors.accent,
                inactiveThumbColor: AppColors.textMuted,
                inactiveTrackColor: AppColors.surface2,
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.d,
    required this.icon,
    required this.label,
    this.subtitle,
    required this.onTap,
  });

  final Dims d;
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: d.touch(64)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: d(16), vertical: d(10)),
        child: Opacity(
          opacity: onTap == null ? 0.6 : 1,
          child: Row(
            children: [
              Icon(icon, size: d(22), color: AppColors.text),
              SizedBox(width: d(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: fredoka(d(17), weight: FontWeight.w600)),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: fredoka(
                          d(13),
                          weight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: d(24),
                  color: AppColors.textMuted,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
