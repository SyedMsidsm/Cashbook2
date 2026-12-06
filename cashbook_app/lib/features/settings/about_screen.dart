import 'package:material_ui/material_ui.dart';

import '../../core/phone_tools.dart';
import '../../l10n/app_localizations.dart';

/// About (spec 3.8): who made it, that it is free, where the data stays, and
/// the version.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, this.tools = const PhoneTools()});
  final PhoneTools tools;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    const big = TextStyle(fontSize: 18);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.aboutTitle,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              t.appName,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Text(t.aboutMadeBy, style: big),
            const SizedBox(height: 12),
            Text(t.aboutFree, style: big),
            const SizedBox(height: 12),
            Text(t.aboutData, style: big),
            const SizedBox(height: 12),
            FutureBuilder(
              future: tools.phoneFolder.version(),
              builder: (context, snapshot) {
                final version = snapshot.data ?? '';
                return version.isEmpty
                    ? const SizedBox.shrink()
                    : Text(
                        t.aboutVersion(version),
                        key: const Key('about-version'),
                        style: big,
                      );
              },
            ),
          ],
        ),
      ),
    );
  }
}
