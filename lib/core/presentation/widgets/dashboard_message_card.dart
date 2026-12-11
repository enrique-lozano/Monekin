import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/widgets/inline_info_card.dart';

/// Card with a message for the user (a suggestion or a warning) shown on top of
/// the dashboard. It has a translucent gradient with a soft light that moves
/// slowly, and an icon that barely floats. Both are still when the system asks
/// to reduce the animations.
class DashboardMessageCard extends StatefulWidget {
  const DashboardMessageCard({
    super.key,
    required this.mode,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
    this.margin = const EdgeInsets.only(bottom: 16),
  });

  /// Defines the colors: [InlineInfoCardMode.info] for suggestions and
  /// [InlineInfoCardMode.warn] for warnings
  final InlineInfoCardMode mode;
  final IconData icon;
  final String title;
  final String message;

  /// Buttons of the card. The first one is the main action
  final List<Widget> actions;

  final EdgeInsetsGeometry margin;

  /// Style for the main action button, to be used by the buttons of the
  /// [actions] that need to stand out over the card background
  static ButtonStyle primaryActionStyle(
    BuildContext context,
    InlineInfoCardMode mode,
  ) {
    final accent = mode.resolveIconColor(context);

    return FilledButton.styleFrom(
      backgroundColor: accent,
      foregroundColor:
          ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
          ? Colors.white
          : Colors.black,
    );
  }

  static ButtonStyle secondaryActionStyle(
    BuildContext context,
    InlineInfoCardMode mode,
  ) {
    return TextButton.styleFrom(
      foregroundColor: mode.resolveIconColor(context),
    );
  }

  @override
  State<DashboardMessageCard> createState() => _DashboardMessageCardState();
}

class _DashboardMessageCardState extends State<DashboardMessageCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.mode.resolveBgColor(context);
    final accent = widget.mode.resolveIconColor(context);
    final textTheme = Theme.of(context).textTheme;

    final badge = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.translate(
        // Two floats per loop of the light
        offset: Offset(0, math.sin(_controller.value * 4 * math.pi) * 3),
        child: child,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent.withValues(alpha: 0.18),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(widget.icon, color: accent, size: 24),
        ),
      ),
    );

    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          badge,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(widget.message, style: textTheme.bodyMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: widget.actions,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: widget.margin,
      child: AnimatedBuilder(
        animation: _controller,
        child: content,
        builder: (context, child) {
          // 0 -> 1 -> 0 along the loop
          final shift = (math.sin(_controller.value * 2 * math.pi) + 1) / 2;

          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
              gradient: LinearGradient(
                begin: Alignment.lerp(
                  Alignment.topLeft,
                  Alignment.centerLeft,
                  shift,
                )!,
                end: Alignment.lerp(
                  Alignment.bottomRight,
                  Alignment.centerRight,
                  shift,
                )!,
                colors: [
                  bgColor.withValues(alpha: 0.7),
                  accent.withValues(alpha: 0.2),
                  bgColor.withValues(alpha: 0.7),
                ],
              ),
            ),
            child: child,
          );
        },
      ),
    );
  }
}
