import 'package:flutter/foundation.dart';

import '../../core/phone_tools.dart';

/// Removes the bill photos of entries erased for good. A file that cannot be
/// removed is only wasted space: the entries are gone either way.
Future<void> removePhotos(PhoneTools tools, List<String> names) async {
  if (names.isEmpty) return;
  try {
    (await tools.billPhotos()).delete(names);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
  }
}
