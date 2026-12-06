import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// The top bar while selecting entries: how many are ticked, and a way out.
AppBar selectionAppBar(AppL10n t, int count, VoidCallback onClose) => AppBar(
  leading: IconButton(
    tooltip: t.stopSelecting,
    icon: const Icon(Icons.close),
    onPressed: onClose,
  ),
  title: Text(
    t.selectedCount(count),
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
  ),
);

/// At the bottom while selecting: Select all, and Delete.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.allTicked,
    required this.onAll,
    required this.onDelete,
  });

  final int count;
  final bool allTicked;

  /// True ticks every entry on screen, false unticks them.
  final ValueChanged<bool> onAll;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    const words = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('select-all'),
                onPressed: () => onAll(!allTicked),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: shape,
                ),
                child: Text(
                  allTicked ? t.selectNone : t.selectAll,
                  textAlign: TextAlign.center,
                  style: words,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                key: const Key('delete-selected'),
                onPressed: count == 0 ? null : onDelete,
                style: FilledButton.styleFrom(
                  backgroundColor: CbColors.redText,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: shape,
                ),
                child: Text(t.delete, style: words),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
