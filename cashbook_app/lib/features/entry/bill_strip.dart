import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';

/// Small pictures of the entry's bills. A tap shows one large, where it can
/// be deleted.
class BillStrip extends StatelessWidget {
  const BillStrip({super.key, required this.files, required this.onDelete});

  /// The photos' places on the phone.
  final List<String> files;
  final ValueChanged<int> onDelete;

  /// A photo that is missing shows a plain sign instead.
  Widget _picture(String path, {double? size, BoxFit? fit}) => Image.file(
    File(path),
    width: size,
    height: size,
    fit: fit,
    // Small pictures are decoded small, to save memory.
    cacheWidth: size == null ? null : (size * 3).round(),
    errorBuilder: (_, _, _) => SizedBox(
      width: size,
      height: size,
      child: const Icon(Icons.broken_image_outlined),
    ),
  );

  Future<void> _open(BuildContext context, int i) async {
    final t = AppL10n.of(context);
    final delete = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: Text(t.billNumber(i + 1)),
            actions: [
              IconButton(
                tooltip: t.deleteBill,
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final sure = await confirmDelete(context, t.deleteBillAsk);
                  if (sure && context.mounted) Navigator.pop(context, true);
                },
              ),
            ],
          ),
          // Pinch to read the small print.
          body: InteractiveViewer(
            maxScale: 6,
            child: Center(child: _picture(files[i])),
          ),
        ),
      ),
    );
    if (delete == true) onDelete(i);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, path) in files.indexed)
          Semantics(
            button: true,
            label: t.billNumber(i + 1),
            child: InkWell(
              key: Key('bill-$i'),
              onTap: () => _open(context, i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _picture(path, size: 72, fit: BoxFit.cover),
              ),
            ),
          ),
      ],
    );
  }
}
