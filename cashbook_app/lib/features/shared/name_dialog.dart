import 'package:material_ui/material_ui.dart';

import '../../core/text_direction.dart';
import '../../l10n/app_localizations.dart';

/// Long enough for any name, short enough to fit the top bar.
const nameLength = 30;

/// Asks for a name; an empty one cannot be saved. Null if he cancels.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String label,
  String name = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, label: label, name: name),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.label,
    required this.name,
  });
  final String title;
  final String label;
  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late String _name = widget.name;

  void _save() {
    if (_name.trim().isNotEmpty) Navigator.pop(context, _name.trim());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: TextFormField(
        initialValue: widget.name,
        autofocus: true,
        maxLength: nameLength,
        textCapitalization: TextCapitalization.words,
        textDirection: directionOf(_name),
        decoration: InputDecoration(labelText: widget.label),
        onChanged: (v) => setState(() => _name = v),
        onFieldSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        TextButton(
          onPressed: _name.trim().isEmpty ? null : _save,
          child: Text(t.save),
        ),
      ],
    );
  }
}
