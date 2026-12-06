import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/start_screen.dart';
import 'data/database.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Not awaited: the intro starts at once while the database opens.
  runApp(
    CashBookApp(
      db: openCashDb(),
      onScreen: whenSeen(WidgetsBinding.instance.waitUntilFirstFrameRasterized),
    ),
  );
}
