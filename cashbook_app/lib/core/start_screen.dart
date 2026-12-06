import 'dart:async';

import 'package:flutter/services.dart';

/// Android's side of it is in MainActivity.
const startChannel = MethodChannel('cashbook/start');

/// How long to wait to hear that the start-up screen has gone, before playing
/// the intro anyway.
const startScreenLimit = Duration(seconds: 2);

/// Completes when he can see the app: Flutter has drawn ([firstFrame]) and the
/// phone's own start-up screen, which stays on top a little longer, has gone.
/// It never fails and never waits for ever.
Future<void> whenSeen(Future<void> firstFrame) async {
  await firstFrame;
  try {
    await startChannel.invokeMethod<void>('gone').timeout(startScreenLimit);
  } on TimeoutException {
    // Play rather than stay on a blank blue screen.
  } on PlatformException {
    // The same.
  } on MissingPluginException {
    // The same.
  }
}
