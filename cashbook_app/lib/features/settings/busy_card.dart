import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'restore_flow.dart';

/// What the two backup cards share: no second tap while one job runs, a moving
/// bar only while the app itself is working, and no leaving half way.
mixin Busy<W extends StatefulWidget> on State<W> {
  bool busy = false;

  /// True only while the app itself is working, not while he is choosing.
  bool working = false;

  Future<void> whileBusy(Future<void> Function() job) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<T> work<T>(Future<T> Function() job) async {
    setState(() => working = true);
    try {
      return await job();
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Widget busyCard({required String title, required List<Widget> children}) =>
      PopScope(
        canPop: !busy,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (working) const LinearProgressIndicator(),
                ...children,
              ],
            ),
          ),
        ),
      );

  Widget mainButton(
    String key,
    String text,
    IconData icon,
    VoidCallback onTap,
  ) => FilledButton.icon(
    key: Key(key),
    onPressed: busy ? null : onTap,
    style: FilledButton.styleFrom(
      backgroundColor: CbColors.zeroText,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(52),
    ),
    icon: Icon(icon),
    label: Text(text, textAlign: TextAlign.center),
  );

  Widget quietButton(
    String key,
    String text,
    IconData icon,
    VoidCallback onTap,
  ) => OutlinedButton.icon(
    key: Key(key),
    onPressed: busy ? null : onTap,
    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
    icon: Icon(icon),
    label: Text(text, textAlign: TextAlign.center),
  );
}

/// Back to the cash book after a restore; it reads everything again. The frame
/// in between lets Back work again after the busy time.
Future<void> closeAfterRestore(BuildContext context) async {
  sayInSettings(context, AppL10n.of(context).restored);
  await WidgetsBinding.instance.endOfFrame;
  if (context.mounted) Navigator.pop(context);
}
