import 'package:flutter/services.dart';

/// Where the nightly backup goes: his Google Drive, a folder on the phone, or
/// both (spec 3.8).
enum BackupTarget { drive, phone, both }

/// The folder backup's state. [folder] is the folder's name, once chosen.
typedef PhoneStatus = ({
  BackupTarget target,
  String? folder,
  DateTime? last,
  bool problem,
});

const PhoneStatus phoneDefault = (
  target: BackupTarget.drive,
  folder: null,
  last: null,
  problem: false,
);

/// Backups in a folder on the phone, done by the Android side (backup/PhoneFolder.kt).
/// A failed call throws a [PlatformException]. The tests use a fake.
class PhoneLink {
  const PhoneLink();

  static const _channel = MethodChannel('cashbook/drive');

  Future<PhoneStatus> status() async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>(
        'phoneStatus',
      );
      final last = map?['last'] as int?;
      return (
        target:
            BackupTarget.values.asNameMap()[map?['target']] ??
            BackupTarget.drive,
        folder: map?['folder'] as String?,
        last: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
        problem: map?['problem'] == true,
      );
    } on MissingPluginException {
      return phoneDefault; // Not on a phone.
    }
  }

  /// Whether a night's copy of the cash book is needed at all.
  static bool needsCopy(PhoneStatus s) =>
      s.folder != null && s.target != BackupTarget.drive;

  Future<void> setTarget(BackupTarget target, String snapshot) => _channel
      .invokeMethod('setTarget', {'target': target.name, 'snapshot': snapshot});

  /// The phone's folder chooser. False if he closed it.
  Future<bool> pickFolder(String snapshot) async =>
      await _channel.invokeMethod<bool>('pickFolder', {'snapshot': snapshot}) ??
      false;

  Future<void> backUpNow(String snapshot) =>
      _channel.invokeMethod('phoneBackupNow', {'snapshot': snapshot});

  /// Newest first: id, size and date.
  Future<List<({String id, int size, DateTime made})>> list() async => [
    for (final item in await _channel.invokeListMethod<Map>('phoneList') ?? [])
      (
        id: item['id'] as String,
        size: item['size'] as int,
        made:
            DateTime.tryParse(item['created'] as String)?.toLocal() ??
            DateTime.fromMillisecondsSinceEpoch(0),
      ),
  ];

  Future<void> download(String id, String path) =>
      _channel.invokeMethod('phoneDownload', {'id': id, 'path': path});

  /// "1.0.0 (15)".
  Future<String> version() async {
    try {
      return await const MethodChannel('cashbook/files')
              .invokeMethod<String>('version') ??
          '';
    } on MissingPluginException {
      return '';
    }
  }
}
