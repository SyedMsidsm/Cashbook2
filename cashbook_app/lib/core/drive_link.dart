import 'package:flutter/services.dart';

/// Whether his Google account is connected, and how the last backup went.
typedef DriveStatus = ({
  bool connected,
  String? account,
  DateTime? lastSuccess,
  String? problem,
});

const DriveStatus notConnected = (
  connected: false,
  account: null,
  lastSuccess: null,
  problem: null,
);

/// One backup in his Drive.
typedef DriveBackup = ({String id, int size, DateTime made});

/// The Google Drive backup, done by the Android side (backup/*.kt): it signs
/// in, uploads at night and fetches. A failed call throws a
/// [PlatformException] whose code says why. The tests use a fake.
class DriveLink {
  const DriveLink();

  static const _channel = MethodChannel('cashbook/drive');

  Future<DriveStatus> status() async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>('status');
      final last = map?['lastSuccess'] as int?;
      return (
        connected: map?['connected'] == true,
        account: map?['account'] as String?,
        lastSuccess: last == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(last),
        problem: map?['problem'] as String?,
      );
    } on MissingPluginException {
      // Not on a phone.
      return notConnected;
    }
  }

  /// Connects his Google account and turns the nightly backup on. The night
  /// job sends the file at [snapshot]. False if he closed Google's screen.
  Future<bool> connect(String snapshot) async =>
      await _channel.invokeMethod<bool>('connect', {'snapshot': snapshot}) ??
      false;

  Future<void> disconnect() => _channel.invokeMethod('disconnect');

  Future<void> backupNow(String snapshot) =>
      _channel.invokeMethod('backupNow', {'snapshot': snapshot});

  /// Newest first.
  Future<List<DriveBackup>> list() async => [
    for (final item in await _channel.invokeListMethod<Map>('list') ?? [])
      (
        id: item['id'] as String,
        size: item['size'] as int,
        made:
            DateTime.tryParse(item['created'] as String)?.toLocal() ??
            DateTime.fromMillisecondsSinceEpoch(0),
      ),
  ];

  Future<void> download(String id, String path) =>
      _channel.invokeMethod('download', {'id': id, 'path': path});

  /// Android's battery list, where this app's limit can be removed.
  Future<void> batterySettings() => _channel.invokeMethod('batterySettings');
}
