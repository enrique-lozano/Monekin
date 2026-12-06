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
      title: t.whats_new.title(version: majorMinorOf(notes.version)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final highlight in highlights)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(highlight)),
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
