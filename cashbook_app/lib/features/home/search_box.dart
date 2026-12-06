import 'package:material_ui/material_ui.dart';

import '../../core/text_direction.dart';
import '../../l10n/app_localizations.dart';

/// The search box with the old searches under it while he is typing in it.
class SearchBox extends StatefulWidget {
  const SearchBox({
    super.key,
    required this.controller,
    required this.old,
    required this.onChanged,
    required this.onSearch,
    required this.onForget,
  });

  final TextEditingController controller;

  /// The old searches to show for what is typed now.
  final List<String> old;
  final VoidCallback onChanged;

  /// The keyboard's search key, or a tap on an old search.
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onForget;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: TextField(
            controller: widget.controller,
            // The screen is rebuilt as he types.
            textDirection: directionOf(widget.controller.text),
            focusNode: _focus,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) => widget.onChanged(),
            onSubmitted: widget.onSearch,
            decoration: InputDecoration(
              hintText: t.searchEntries,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Theme.of(context).cardTheme.color,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        if (_focus.hasFocus)
          for (final search in widget.old)
            ListTile(
              tileColor: Theme.of(context).cardTheme.color,
              leading: const Icon(Icons.history),
              title: UserText(search),
              trailing: IconButton(
                tooltip: t.forgetSearch,
                icon: const Icon(Icons.close),
                onPressed: () => widget.onForget(search),
              ),
              onTap: () {
                _focus.unfocus();
                widget.onSearch(search);
              },
            ),
      ],
    );
  }
}
