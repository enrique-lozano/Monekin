import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/whats_new/whats_new_notes.dart';
import 'package:monekin/core/presentation/widgets/modal_container.dart';
import 'package:monekin/core/utils/app_utils.dart';
import 'package:monekin/core/utils/open_external_url.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

const _maxHighlights = 5;

/// Bottom sheet on mobile, dialog on wide layouts
Future<void> showWhatsNewSheet(BuildContext context, WhatsNewNotes notes) {
  if (AppUtils.isMobileLayout(context)) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => WhatsNewSheet(notes: notes),
    );
  }

  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: WhatsNewSheet(notes: notes),
        ),
      ),
    ),
  );
}

class WhatsNewSheet extends StatelessWidget {
  const WhatsNewSheet({super.key, required this.notes});

  final WhatsNewNotes notes;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = Theme.of(context).colorScheme;

    final highlights = notes.highlights.take(_maxHighlights);
    final hasMore = notes.highlights.length > _maxHighlights;

    return ModalContainer(
      title: t.whats_new.title,
      titleBuilder: (title) {
        return Row(
          spacing: 12,
          children: [
            Icon(Icons.book_rounded, color: colors.primary),
            Expanded(child: Text(title)),
          ],
        );
      },
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Text(
                  t.whats_new.version(version: notes.version),
                  style: Theme.of(context).textTheme.labelMedium!
                      .copyWith(color: colors.onPrimaryContainer),
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (final highlight in highlights)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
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
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Text(highlight),
                      ),
                    ),
                  ],
                ),
              ),
            if (hasMore)
              Text(
                t.whats_new.and_more,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
          ],
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: TextButton.icon(
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(t.whats_new.full_notes),
                onPressed: () => openExternalURL(
                  context,
                  'https://github.com/enrique-lozano/Monekin/releases/tag/v${notes.version}',
                ),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.whats_new.got_it),
            ),
          ],
        ),
      ),
    );
  }
}
