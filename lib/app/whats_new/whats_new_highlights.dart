import 'package:material_ui/material_ui.dart';

/// List of highlights, each one with a small tinted icon
class WhatsNewHighlights extends StatelessWidget {
  const WhatsNewHighlights({super.key, required this.highlights});

  final Iterable<String> highlights;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        for (final highlight in highlights)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 12,
                  color: colors.primary,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(highlight),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
