import 'package:material_ui/material_ui.dart';

/// A screen's bottom bar, for Scaffold.bottomNavigationBar: it stays above the
/// keyboard, and messages appear above it instead of covering its buttons.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final room =
        media.size.height -
        media.padding.top -
        kToolbarHeight -
        media.viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      // With very large text and the keyboard up it may not all fit: then it
      // scrolls, showing its end first.
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: room * .7),
        child: SingleChildScrollView(reverse: true, child: child),
      ),
    );
  }
}
