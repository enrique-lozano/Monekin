import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/extensions/color.extensions.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/theme.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

import '../../../core/presentation/app_colors.dart';

class DonateButton extends StatelessWidget {
  const DonateButton({super.key});

  Future<void> _donate() async {
    try {
      if (await PlusService.instance.donate()) {
        MonekinSnackbar.success(SnackbarParams(t.more.help_us.donate_success));
      }
    } catch (e) {
      MonekinSnackbar.error(
        SnackbarParams.fromError(t.more.help_us.donate_err),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: InkWell(
        radius: 8,
        onTap: _donate,
        child: Card(
          clipBehavior: Clip.hardEdge,
          margin: const EdgeInsets.all(0),
          color: isAppInLightBrightness(context)
              ? AppColors.of(context).danger.lighten(0.8)
              : AppColors.of(context).danger.withOpacity(0.2),
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: Theme.of(context).colorScheme.tertiary,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.volunteer_activism_rounded,
                  color: Theme.of(context).colorScheme.tertiary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.more.help_us.donate,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        t.more.help_us.donate_descr,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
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
