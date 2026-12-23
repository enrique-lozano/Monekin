import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// The Plus ID of the user, with a button to copy it
class PlusIdField extends StatelessWidget {
  const PlusIdField({super.key, required this.plusId});

  final String plusId;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(
              child: SelectableText(
                plusId,
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: t.plus.welcome.copy_plus_id,
              icon: const Icon(Icons.copy_rounded, size: 20),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: plusId));
                MonekinSnackbar.success(SnackbarParams(t.plus.welcome.copied));
              },
            ),
          ],
        ),
      ),
    );
  }
}
