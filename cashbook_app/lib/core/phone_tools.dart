import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import 'drive_link.dart';
import 'phone_link.dart';
import 'widget_link.dart';

/// What the app asks of the phone: the camera, voice typing, files, PDF and
/// sharing, and a place for bill photos. The tests give their own.
class PhoneTools {
  const PhoneTools();

  /// A bill photo from the camera, or one already on the phone. It comes
  /// shrunk, so backups stay small but a bill can still be read. Null if he
  /// cancelled.
  // shortcut: if Android closes the app while the camera is open, that photo is
  // lost (image_picker's retrieveLostData); add it if it ever happens.
  Future<String?> pickPhoto({required bool camera}) async =>
      (await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 75,
      ))?.path;

  /// The phone's own speech-to-text screen ("en-IN" or "ur-PK"). The words, or
  /// null if he cancelled. Throws if the phone has no voice typing.
  Future<String?> listen(String language) =>
      const MethodChannel('cashbook/speech')
          .invokeMethod<String>('listen', {'locale': language});

  /// The phone's own file chooser. Null if he closed it.
  Future<({String name, Uint8List bytes})?> pickFile() async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    return (name: file.name, bytes: await file.readAsBytes());
  }

  /// A new empty place for a file that is about to be shared. Old ones are
  /// cleared away first: they hold his entries.
  Future<Directory> shareFolder() async {
    final folder = Directory('${Directory.systemTemp.path}/exports');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
    return folder..createSync(recursive: true);
  }

  /// A file he chose, as a place on the phone (a Drive file is fetched first
  /// by the Drive app). Null if he closed the chooser.
  Future<String?> pickPath() async => (await FilePicker.pickFile())?.path;

  /// The phone's own "Save to" screen: the phone's storage or his Google
  /// Drive. False if he closed it.
  Future<bool> saveCopy(String path, String name) async =>
      await const MethodChannel('cashbook/files')
          .invokeMethod<bool>('save', {'path': path, 'name': name}) ??
      false;

  /// Android draws the PDF (PdfTable.kt) and saves it at [path].
  Future<void> makePdf(Map<String, Object> page, String path) =>
      const MethodChannel('cashbook/pdf')
          .invokeMethod('make', {'page': page, 'path': path});

  /// The phone's share sheet: WhatsApp, Drive, email and the rest.
  Future<void> shareFile(String path) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
  }

  /// The home screen widgets.
  WidgetLink get widgets => const WidgetLink();

  /// Google Drive.
  DriveLink get drive => const DriveLink();

  /// A folder on the phone.
  PhoneLink get phoneFolder => const PhoneLink();

  /// Where the copy for the night's Drive backup is kept, inside the app.
  Future<String> snapshotPath() async =>
      '${await getDatabasesPath()}/backup/latest.zip';

  /// Bill photos live next to the database, inside the app.
  Future<BillPhotos> billPhotos() async =>
      BillPhotos(Directory('${await getDatabasesPath()}/bill_photos'));
}

/// The database keeps only each photo's file name, so a restore on another
/// phone finds it.
class BillPhotos {
  BillPhotos(this.folder);
  final Directory folder;

  File file(String name) => File('${folder.path}/$name');

  // The synchronous calls are fine for a few small files, and they also run
  // inside screen tests.

  /// Copies a new photo in and returns its name.
  String add(String source) {
    folder.createSync(recursive: true);
    var n = DateTime.now().microsecondsSinceEpoch;
    while (file('bill_$n.jpg').existsSync()) {
      n++;
    }
    final name = 'bill_$n.jpg';
    File(source).copySync(file(name).path);
    return name;
  }

  void delete(Iterable<String> names) {
    for (final name in names) {
      final f = file(name);
      if (f.existsSync()) f.deleteSync();
    }
  }
}
