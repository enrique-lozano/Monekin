import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/whats_new/whats_new.service.dart';
import 'package:monekin/app/whats_new/whats_new_highlights.dart';
import 'package:monekin/app/whats_new/whats_new_notes.dart';
import 'package:monekin/core/extensions/padding.extension.dart';
import 'package:monekin/core/presentation/widgets/no_results.dart';
import 'package:monekin/core/utils/open_external_url.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

const _releasesUrl = 'https://github.com/enrique-lozano/Monekin/releases';

/// The highlights of the latest versions of the app
class WhatsNewPage extends StatefulWidget {
  const WhatsNewPage({super.key});

  @override
  State<WhatsNewPage> createState() => _WhatsNewPageState();
}

class _WhatsNewPageState extends State<WhatsNewPage> {
  final Future<List<WhatsNewNotes>?> _releases = WhatsNewService.instance
      .fetchReleases();

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);

    return PageFramework(
      title: t.whats_new.about_entry,
      body: FutureBuilder(
        future: _releases,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          final releases = snapshot.data;

          if (releases == null || releases.isEmpty) {
            return NoResults(
              showIllustration: false,
              icon: Icons.cloud_off_rounded,
              description: t.whats_new.load_error,
              bottom: TextButton(
                onPressed: () => openExternalURL(context, _releasesUrl),
                child: Text(t.whats_new.view_on_github),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16).withSafeBottom(context),
            children: [
              Text(
                t.whats_new.page_subtitle,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              for (final release in releases) _ReleaseCard(release: release),
              Align(
                child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(t.whats_new.all_releases),
                  onPressed: () => openExternalURL(context, _releasesUrl),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({required this.release});

  final WhatsNewNotes release;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final date = release.date;

    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t.whats_new.version(version: release.version),
                  style: Theme.of(context).textTheme.titleMedium!
                      .copyWith(fontWeight: FontWeight.bold),
                ),
                if (date != null)
                  Text(
                    DateFormat.yMMMd().format(date.toLocal()),
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            WhatsNewHighlights(highlights: release.highlights),
          ],
        ),
      ),
    );
  }
}
