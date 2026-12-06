import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../data/accounts.dart';
import '../../data/entries.dart';
import '../../data/export.dart';
import '../../l10n/app_localizations.dart';

enum ExportKind { pdf, excel }

/// Asks "this period or picked dates", makes the PDF or Excel file of the
/// account on screen and opens the phone's share sheet (spec §3.5).
Future<void> exportEntries(
  BuildContext context, {
  required ExportKind kind,
  required Database db,
  required Account account,
  required Period period,
  required PhoneTools tools,
  required DateTime now,
}) async {
  final t = AppL10n.of(context);
  final urdu = Localizations.localeOf(context).languageCode == 'ur';
  final messenger = ScaffoldMessenger.of(context);
  // Clearing also drops one still waiting, so the newest shows at once.
  void say(String message) => messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );

  final picked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SingleChildScrollView(
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                kind == ExportKind.pdf ? t.pdfExport : t.excelExport,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ListTile(
              key: const Key('export-period'),
              leading: const Icon(Icons.event_available_outlined),
              title: Text(t.thisPeriod, style: const TextStyle(fontSize: 18)),
              subtitle: Text(rangeText(t, period.range)),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              key: const Key('export-dates'),
              leading: const Icon(Icons.date_range_outlined),
              title: Text(t.pickDates, style: const TextStyle(fontSize: 18)),
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    ),
  );
  if (picked == null || !context.mounted) return;

  var range = period.range;
  if (picked) {
    final days = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100, 12, 31),
      currentDate: now,
    );
    if (days == null || !context.mounted) return;
    final DateTime(:year, :month, :day) = days.end;
    // Up to the end of the last day picked.
    range = (DateUtils.dateOnly(days.start), DateTime(year, month, day + 1));
  }

  try {
    final entries = await listEntries(db, account.id, range);
    if (entries.isEmpty) return say(t.nothingToExport);
    say(t.makingFile);
    final Directory folder = await tools.shareFolder();
    final ending = kind == ExportKind.pdf ? 'pdf' : 'xlsx';
    final path =
        '${folder.path}/${exportFileName(t, account.name, range, ending)}';
    if (kind == ExportKind.pdf) {
      await tools.makePdf(
        exportPdfPage(t, account.name, range, entries, rtl: urdu),
        path,
      );
    } else {
      File(path).writeAsBytesSync(exportXlsx(t, account.name, range, entries));
    }
    tools.widgets.notice(
      'n9',
      'Your ${kind == ExportKind.pdf ? 'PDF' : 'Excel file'} is ready',
      account.name,
    );
    await tools.shareFile(path);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    say(t.exportError);
  }
}
