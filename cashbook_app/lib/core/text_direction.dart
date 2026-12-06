import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';

/// The way his own words read: right to left when they start in Urdu. Null
/// (the app's own left to right) otherwise.
TextDirection? directionOf(String text) =>
    Bidi.startsWithRtl(text) ? TextDirection.rtl : null;

/// Words he typed, in their own reading order. They stay on the left, in line
/// with the rest of the English screen.
class UserText extends StatelessWidget {
  const UserText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textDirection: directionOf(text),
    textAlign: TextAlign.left,
    style: style,
  );
}

/// Rebuilds a text box as he types, so Urdu runs from the right.
class FollowsTyping extends StatelessWidget {
  const FollowsTyping({
    super.key,
    required this.controller,
    required this.builder,
  });
  final TextEditingController controller;
  final Widget Function(TextDirection? direction) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, value, _) => builder(directionOf(value.text)),
  );
}
