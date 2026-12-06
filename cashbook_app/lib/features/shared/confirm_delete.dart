import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Every delete asks first, with Keep / Delete (spec §1). True means go
/// ahead; [keep] and [delete] rename the two buttons.
Future<bool> confirmDelete(
  BuildContext context,
  String question, {
  String? keep,
  String? delete,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) {
        final t = AppL10n.of(context);
        return AlertDialog(
          scrollable: true,
          content: Text(question, style: const TextStyle(fontSize: 18)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(keep ?? t.keep),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(delete ?? t.delete),
            ),
          ],
        );
      },
    ) ??
    false;
