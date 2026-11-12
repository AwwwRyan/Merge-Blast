import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';

/// Global tap feedback (sound + haptic) for every button. Set by the app.
abstract final class UiFeedback {
  static VoidCallback? onTap;

  static VoidCallback? wrap(VoidCallback? action) => action == null
      ? null
      : () {
          onTap?.call();
          action();
        };
}

/// Big yellow button with the solid "3D" shadow (PLAY, REVIVE).
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.d,
    this.icon,
    this.height = 68,
    this.fontSize = 26,
    this.radius = 22,
    this.trailing,
  });

  final String label;
  final VoidCallback? onPressed;
  final Dims d;
  final IconData? icon;
  final double height;
  final double fontSize;
  final double radius;
  final Widget? trailing;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final shadow = d(6);
    final enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: UiFeedback.wrap(widget.onPressed),
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: SizedBox(
            height: d.touch(widget.height) + shadow,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: d.touch(widget.height),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.accentShadow,
                      borderRadius: BorderRadius.circular(d(widget.radius)),
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 60),
                  left: 0,
                  right: 0,
                  top: _down ? shadow * 0.7 : 0,
                  height: d.touch(widget.height),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(d(widget.radius)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(
                            widget.icon,
                            size: d(widget.fontSize * 0.95),
                            color: AppColors.tileText,
                          ),
                          SizedBox(width: d(10)),
                        ],
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              style: fredoka(
                                d(widget.fontSize),
                                weight: FontWeight.w700,
                                color: AppColors.tileText,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                        if (widget.trailing != null) ...[
                          SizedBox(width: d(10)),
                          widget.trailing!,
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// #2A2E55 button, 52 tall, radius 16 (Themes, Stats, Undo, Home ...).
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.d,
    this.icon,
    this.trailing,
    this.height = 52,
    this.dimmed,
  });

  final String label;
  final VoidCallback? onPressed;
  final Dims d;
  final IconData? icon;
  final Widget? trailing;
  final double height;

  /// Draw as disabled even if tappable (defaults to `onPressed == null`).
  final bool? dimmed;

  @override
  Widget build(BuildContext context) {
    final enabled = !(dimmed ?? onPressed == null);
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(d(16)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: UiFeedback.wrap(onPressed),
          child: SizedBox(
            height: d.touch(height),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: d(20), color: AppColors.text),
                  SizedBox(width: d(8)),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: fredoka(d(17), weight: FontWeight.w600),
                  ),
                ),
                if (trailing != null) ...[SizedBox(width: d(8)), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Square icon button on a #1F2240 surface (pause, settings, back).
class IconSquareButton extends StatelessWidget {
  const IconSquareButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.d,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Dims d;

  @override
  Widget build(BuildContext context) {
    final size = d.touch(44);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(d(14)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: UiFeedback.wrap(onPressed),
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              icon,
              size: d(22),
              color: AppColors.text,
              semanticLabel: tooltip,
            ),
          ),
        ),
      ),
    );
  }
}

/// The yellow "AD" badge on rewarded buttons.
class AdBadge extends StatelessWidget {
  const AdBadge({super.key, required this.d});

  final Dims d;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: d(6), vertical: d(2)),
    decoration: BoxDecoration(
      color: AppColors.accent,
      borderRadius: BorderRadius.circular(d(6)),
    ),
    child: Text(
      'AD',
      style: fredoka(d(11), weight: FontWeight.w700, color: AppColors.tileText),
    ),
  );
}

/// A rewarded-ad button: says what you get, carries the AD badge, and can
/// pulse gently to draw attention.
class RewardedButton extends StatefulWidget {
  const RewardedButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.d,
    this.pulse = false,
    this.onUnavailable,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Dims d;
  final bool pulse;

  /// Called when the button is tapped while [onPressed] is null (e.g. no ad
  /// loaded yet), so the player learns why nothing happened.
  final VoidCallback? onUnavailable;

  @override
  State<RewardedButton> createState() => _RewardedButtonState();
}

class _RewardedButtonState extends State<RewardedButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(RewardedButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final on = widget.pulse && widget.onPressed != null;
    if (on && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!on && _c.isAnimating) {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.scale(
          scale: 1 + 0.035 * t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(d(16)),
              boxShadow: t > 0
                  ? [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.45 * t),
                        blurRadius: d(14) * t,
                      ),
                    ]
                  : null,
              border: t > 0
                  ? Border.all(
                      color: AppColors.accent.withValues(alpha: t),
                      width: 2,
                    )
                  : null,
            ),
            child: child,
          ),
        );
      },
      child: SecondaryButton(
        label: widget.label,
        icon: widget.icon,
        onPressed: widget.onPressed ?? widget.onUnavailable,
        dimmed: widget.onPressed == null,
        d: d,
        trailing: AdBadge(d: d),
      ),
    );
  }
}
