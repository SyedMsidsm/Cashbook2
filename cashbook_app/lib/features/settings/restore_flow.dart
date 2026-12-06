import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../data/backup.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';

/// "30-Nov-2026 2:00 AM"
String backupTime(DateTime at) => '${barDate(at)} ${clockTime(at)}';

void sayInSettings(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );

/// What to tell him when Google Drive says no.
String driveProblem(AppL10n t, String code) => switch (code) {
  'no_internet' => t.driveNoInternet,
  'sign_in' => t.driveSignIn,
  'refused' => t.driveRefused,
  'not_found' => t.driveNotFound,
  _ => t.driveError,
};

/// Reads the backup at [path], asks "Replace?", and restores it. True if the
/// cash book was replaced. Problems are told here; [work] shows that the app
/// is busy.
Future<bool> askAndRestore(
  BuildContext context, {
  required Database db,
  required PhoneTools tools,
  required String path,
  required Future<T> Function<T>(Future<T> Function()) work,
}) async {
  final t = AppL10n.of(context);
  try {
    final backup = await work(() => readBackup(path));
    if (!context.mounted) return false;
    final sure = await confirmDelete(
      context,
      t.restoreAsk(
        backupTime(backup.made),
        // What is in the bin is not counted.
        backup.tables['accounts']!.where((a) => a['deleted_at'] == null).length,
        backup.tables['entries']!.where((e) => e['deleted_at'] == null).length,
      ),
      keep: t.cancel,
      delete: t.replace,
    );
    if (!sure) return false;
    await work(() async => restoreBackup(db, await tools.billPhotos(), path));
    return true;
  } on FormatException {
    if (context.mounted) sayInSettings(context, t.notABackup);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    if (context.mounted) sayInSettings(context, t.restoreFailed);
  }
  return false;
}
