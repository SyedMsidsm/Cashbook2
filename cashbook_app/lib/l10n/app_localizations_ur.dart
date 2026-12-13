// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Urdu (`ur`).
class AppL10nUr extends AppL10n {
  AppL10nUr([String locale = 'ur']) : super(locale);

  @override
  String get appName => 'ابوالحسن کی کیش بک';

  @override
  String get pinMake => 'چار ہندسوں کا PIN بنائیں';

  @override
  String get pinAgain => 'PIN دوبارہ لکھیں';

  @override
  String get pinNoMatch => 'دونوں PIN ایک جیسے نہیں۔ دوبارہ کوشش کریں۔';

  @override
  String get pinEnter => 'اپنا PIN لکھیں';

  @override
  String get pinWrong => 'غلط PIN۔ دوبارہ کوشش کریں۔';

  @override
  String get pinForgot => 'PIN بھول گئے؟';

  @override
  String get fpUse => 'فنگر پرنٹ استعمال کریں';

  @override
  String get fpReasonOpen => 'کیش بک کھولنے کے لیے فنگر پرنٹ سینسر کو چھوئیں';

  @override
  String get fpReasonForgot => 'نیا PIN بنانے کے لیے فنگر پرنٹ سینسر کو چھوئیں';

  @override
  String get fpNone =>
      'پہلے فون کی سیٹنگز میں فنگر پرنٹ شامل کریں، پھر «PIN بھول گئے؟» دوبارہ دبائیں۔';

  @override
  String get deleteKey => 'آخری ہندسہ مٹائیں';

  @override
  String get noEntries => 'اس مدت میں کوئی اندراج نہیں';

  @override
  String get openError => 'کیش بک نہیں کھل سکی۔ ایپ بند کر کے دوبارہ کھولیں۔';

  @override
  String get accounts => 'کھاتے';

  @override
  String get repeat => 'Repeat';

  @override
  String get repeatNever => 'Never';

  @override
  String get repeatDay => 'Every day';

  @override
  String get repeatWeek => 'Every week';

  @override
  String get repeatMonth => 'Every month';

  @override
  String get repeatOnDay => 'On day';

  @override
  String get repeatShortMonths => 'A shorter month uses its last day.';

  @override
  String get repeatEntries => 'Repeat entries';

  @override
  String get noRepeats =>
      'No repeat entries yet. Choose Repeat when you add an entry.';

  @override
  String get repeatsHelp =>
      'A due entry is added when you open the app, dated the day it was due.';

  @override
  String get repeatPaused => 'Paused';

  @override
  String get repeatPause => 'Pause';

  @override
  String get repeatResume => 'Start again';

  @override
  String get editRepeat => 'Edit repeat';

  @override
  String get repeatMark => 'Repeat entry';

  @override
  String get edit => 'Edit';

  @override
  String repeatMonthOn(int day) {
    return 'Every month on day $day';
  }

  @override
  String repeatNext(String date) {
    return 'Next: $date';
  }

  @override
  String deleteRepeatAsk(String words) {
    return 'Delete the repeat “$words”? Entries it already made stay.';
  }

  @override
  String savedRepeats(String saved, String date) {
    return '$saved. Repeats next on $date.';
  }

  @override
  String get newAccount => 'نیا کھاتا';

  @override
  String get renameAccount => 'کھاتے کا نام بدلیں';

  @override
  String get accountName => 'کھاتے کا نام';

  @override
  String get rename => 'نام بدلیں';

  @override
  String get delete => 'مٹائیں';

  @override
  String get keep => 'رہنے دیں';

  @override
  String get cancel => 'منسوخ کریں';

  @override
  String get save => 'محفوظ کریں';

  @override
  String deleteAccountAsk(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'کیا $name اور اس کے $count اندراج مٹا دیں؟',
      one: 'کیا $name اور اس کا 1 اندراج مٹا دیں؟',
      zero: 'کیا $name مٹا دیں؟ اس میں کوئی اندراج نہیں۔',
    );
    return '$_temp0';
  }

  @override
  String get periodAll => 'سب';

  @override
  String get periodDaily => 'روزانہ';

  @override
  String get periodWeekly => 'ہفتہ وار';

  @override
  String get periodMonthly => 'ماہانہ';

  @override
  String get periodYearly => 'سالانہ';

  @override
  String get allEntries => 'تمام اندراجات';

  @override
  String get today => 'آج';

  @override
  String get earlier => 'پچھلی مدت';

  @override
  String get later => 'اگلی مدت';

  @override
  String get columnDate => 'تاریخ';

  @override
  String get income => 'آمدنی';

  @override
  String get expense => 'خرچ';

  @override
  String get totalIncome => 'کل آمدنی';

  @override
  String get totalExpense => 'کل خرچ';

  @override
  String get balance => 'بیلنس';

  @override
  String get searchEntries => 'اندراجات تلاش کریں';

  @override
  String get forgetSearch => 'یہ پرانی تلاش ہٹائیں';

  @override
  String get noMatch => 'کوئی اندراج نہیں ملا';

  @override
  String get amountFirst => 'پہلے رقم لکھیں';

  @override
  String get amountWrong => 'رقم دیکھ لیں';

  @override
  String get saveError => 'محفوظ نہیں ہو سکا۔ دوبارہ کوشش کریں۔';

  @override
  String savedIncome(String amount) {
    return '$amount آمدنی میں محفوظ ہو گیا';
  }

  @override
  String savedExpense(String amount) {
    return '$amount خرچ میں محفوظ ہو گیا';
  }

  @override
  String get search => 'تلاش';

  @override
  String savedInAccount(String saved, String account) {
    return '$saved، $account میں';
  }

  @override
  String get deleteEntry => 'یہ اندراج حذف کریں';

  @override
  String deleteEntryAsk(String details, String amount) {
    return 'کیا $details ($amount) مٹا دیں؟ کل رقم اور بیلنس دوبارہ حساب ہوں گے۔';
  }

  @override
  String get entryDeleted => 'اندراج مٹا دیا گیا';

  @override
  String get notes => 'نوٹس';

  @override
  String get speakNotes => 'نوٹس بول کر لکھیں';

  @override
  String get noVoice => 'اس فون میں آواز سے لکھنے کی سہولت نہیں';

  @override
  String get descriptionCategory => 'تفصیل / زمرہ';

  @override
  String get addBills => 'بل شامل کریں';

  @override
  String get addItems => 'اشیاء شامل کریں';

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count اشیاء',
      one: '1 چیز',
    );
    return '$_temp0';
  }

  @override
  String get noPhoto => 'تصویر شامل نہیں ہو سکی';

  @override
  String billNumber(int number) {
    return 'بل $number';
  }

  @override
  String get deleteBill => 'یہ بل مٹائیں';

  @override
  String get deleteBillAsk => 'کیا بل کی یہ تصویر مٹا دیں؟';

  @override
  String get items => 'اشیاء';

  @override
  String get item => 'چیز';

  @override
  String get addLine => 'ایک لائن اور';

  @override
  String get deleteLine => 'یہ لائن مٹائیں';

  @override
  String deleteLineAsk(String name) {
    return 'کیا لائن $name مٹا دیں؟';
  }

  @override
  String itemsTotalIs(String amount) {
    return 'کل $amount';
  }

  @override
  String get useTotal => 'کل رقم لیں';

  @override
  String get calculator => 'کیلکولیٹر';

  @override
  String get typeSum => 'حساب لکھیں';

  @override
  String get sumHelp => 'نمبر اور + − × ÷ لکھیں';

  @override
  String get useAmount => 'یہ رقم لیں';

  @override
  String get dayBefore => 'پچھلا دن';

  @override
  String get dayAfter => 'اگلا دن';

  @override
  String get pickDate => 'تاریخ چنیں';

  @override
  String get saveExit => 'محفوظ کر کے واپس';

  @override
  String get saveContinue => 'محفوظ کر کے اگلا';

  @override
  String get deleteError => 'مٹایا نہیں جا سکا۔ دوبارہ کوشش کریں۔';

  @override
  String get takePhoto => 'تصویر کھینچیں';

  @override
  String get fromPhotos => 'فون کی تصاویر سے';

  @override
  String get leaveAsk => 'محفوظ کیے بغیر واپس جائیں؟ جو لکھا ہے وہ مٹ جائے گا۔';

  @override
  String get keepEditing => 'لکھنا جاری رکھیں';

  @override
  String get leave => 'واپس جائیں';

  @override
  String get pdfExport => 'پی ڈی ایف بنائیں';

  @override
  String get excelExport => 'ایکسل میں ایکسپورٹ کریں';

  @override
  String get thisPeriod => 'یہ مدت';

  @override
  String get pickDates => 'تاریخیں چنیں';

  @override
  String get nothingToExport => 'ان تاریخوں میں کوئی اندراج نہیں';

  @override
  String get makingFile => 'فائل بن رہی ہے…';

  @override
  String get exportError => 'فائل نہیں بن سکی۔ دوبارہ کوشش کریں۔';

  @override
  String get importTitle => 'پرانے اندراجات امپورٹ کریں';

  @override
  String get stepFile => 'فائل';

  @override
  String get stepColumns => 'کالم';

  @override
  String get stepCheck => 'جانچ';

  @override
  String get stepDone => 'مکمل';

  @override
  String stepOf(int number, String name) {
    return 'مرحلہ $number از 4: $name';
  }

  @override
  String get importInto => 'اس کھاتے میں';

  @override
  String get importHelp =>
      'پرانے اندراجات والی ایکسل (.xlsx) یا CSV فائل چنیں، مثلاً پرانی ایپ سے محفوظ کی ہوئی۔ امپورٹ دبانے تک کچھ شامل نہیں ہوگا۔';

  @override
  String get chooseFile => 'فائل چنیں';

  @override
  String get fileEmpty => 'اس فائل میں کچھ نہیں';

  @override
  String get fileOldFormat =>
      'یہ پرانی .xls فائل ہے یا اس پر پاس ورڈ ہے۔ اسے .xlsx یا CSV میں محفوظ کر کے دوبارہ چنیں۔';

  @override
  String get fileTooBig => 'یہ فائل بہت بڑی ہے';

  @override
  String get fileUnreadable =>
      'یہ فائل نہیں پڑھی جا سکی۔ ایکسل (.xlsx) یا CSV فائل چنیں۔';

  @override
  String get next => 'آگے';

  @override
  String get matchHelp => 'دیکھیں کہ ہر کالم کیا ہے۔ جو غلط ہو اسے بدلیں۔';

  @override
  String get sheet => 'شیٹ';

  @override
  String columnNumber(int number) {
    return 'کالم $number';
  }

  @override
  String forExample(String value) {
    return 'مثلاً $value';
  }

  @override
  String get fieldTime => 'وقت';

  @override
  String get fieldType => 'آمدنی یا خرچ';

  @override
  String get fieldAmount => 'رقم';

  @override
  String get fieldSkip => 'چھوڑ دیں';

  @override
  String get needDateAmount => 'تاریخ اور رقم کا کالم چنیں۔';

  @override
  String get rowReady => 'تیار';

  @override
  String get rowNeedsLook => 'دیکھنا ضروری';

  @override
  String get rowDuplicate => 'پہلے سے موجود';

  @override
  String get checkHelp =>
      'صرف تیار لائنیں امپورٹ ہوں گی۔ جن لائنوں کو دیکھنا ہے انہیں فائل میں درست کر کے دوبارہ امپورٹ کریں: جو پہلے سے موجود ہے وہ چھوڑ دیا جائے گا۔';

  @override
  String rowNumber(int number) {
    return 'قطار $number';
  }

  @override
  String get problemDate => 'تاریخ نہیں پڑھی جا سکی';

  @override
  String get problemAmount => 'رقم نہیں پڑھی جا سکی';

  @override
  String get problemType => 'آمدنی یا خرچ واضح نہیں';

  @override
  String importCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count اندراجات امپورٹ کریں',
      one: '1 اندراج امپورٹ کریں',
      zero: 'امپورٹ کے لیے کچھ نہیں',
    );
    return '$_temp0';
  }

  @override
  String importedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count اندراجات امپورٹ ہوئے',
      one: '1 اندراج امپورٹ ہوا',
    );
    return '$_temp0';
  }

  @override
  String leftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count لائنیں دیکھنی ہیں، وہ چھوڑ دی گئیں۔',
      one: '1 لائن دیکھنی ہے، وہ چھوڑ دی گئی۔',
    );
    return '$_temp0';
  }

  @override
  String get done => 'ہو گیا';

  @override
  String get settings => 'Settings';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themePhone => 'Same as phone';

  @override
  String get textSize => 'Text size';

  @override
  String get sizeSmall => 'Small';

  @override
  String get sizeMedium => 'Medium';

  @override
  String get sizeLarge => 'Large';

  @override
  String get sizeExtraLarge => 'Extra large';

  @override
  String get lockAfter => 'Lock again after being away';

  @override
  String minutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get neverBackedUp => 'Not backed up yet';

  @override
  String lastBackup(String when) {
    return 'Last backup: $when';
  }

  @override
  String get backUpNow => 'Back up now';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get backupFailed => 'The backup could not be saved. Try again.';

  @override
  String restoreAsk(String when, int accounts, int entries) {
    String _temp0 = intl.Intl.pluralLogic(
      accounts,
      locale: localeName,
      other: '$accounts accounts',
      one: '1 account',
    );
    String _temp1 = intl.Intl.pluralLogic(
      entries,
      locale: localeName,
      other: '$entries entries',
      one: '1 entry',
    );
    return 'Replace everything in this app with the backup made on $when? It has $_temp0 and $_temp1. What is in the app now will be gone.';
  }

  @override
  String get replace => 'Replace';

  @override
  String get restored => 'Backup restored';

  @override
  String get notABackup =>
      'This file is not a Cash Book backup, or it is damaged';

  @override
  String get restoreFailed =>
      'The backup could not be restored. Nothing was changed.';

  @override
  String get driveBackup => 'Google Drive backup';

  @override
  String get driveHelp =>
      'Every night, around 2, if anything has changed, your cash book as you last left it is saved to your own Google Drive. The last 30 backups are kept. The app uses the internet only for this and to look for new versions of the app.';

  @override
  String get driveNone => 'No Google account connected';

  @override
  String driveConnected(String account) {
    return 'Connected: $account';
  }

  @override
  String get googleAccount => 'Google account';

  @override
  String get driveConnect => 'Connect Google account';

  @override
  String get driveSaved => 'Backed up to Google Drive';

  @override
  String get driveRestore => 'Restore from Drive';

  @override
  String get changeAccount => 'Change account';

  @override
  String get batteryHelp =>
      'A Samsung phone may stop the app at night. Open the battery settings and remove the limit for Cash Book.';

  @override
  String get batterySettings => 'Open battery settings';

  @override
  String get driveNoInternet =>
      'No internet. Try again when there is a connection.';

  @override
  String get driveSignIn =>
      'Google did not give permission. Connect the account again.';

  @override
  String get driveRefused =>
      'Google Drive did not accept it. Is the Drive full?';

  @override
  String get driveNotFound => 'That backup is no longer in Drive.';

  @override
  String get driveError => 'Google Drive had a problem. Try again later.';

  @override
  String get driveEmpty => 'There is no backup in Drive yet';

  @override
  String get tryAgain => 'Try again';

  @override
  String get fileBackup => 'Copy as a file';

  @override
  String get fileBackupHelp =>
      'Save a backup file on this phone, or restore from one. This needs no account.';

  @override
  String get neverSaved => 'No copy saved yet';

  @override
  String lastSaved(String when) {
    return 'Last copy: $when';
  }

  @override
  String get saveACopy => 'Save a copy';

  @override
  String get restoreFile => 'Restore from a file';

  @override
  String get selectEntries => 'Select entries';

  @override
  String get stopSelecting => 'Stop selecting';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get selectNone => 'Select none';

  @override
  String deleteEntriesAsk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries? They go',
      one: '1 entry? It goes',
    );
    return 'Delete $_temp0 to Deleted Transactions for 30 days.';
  }

  @override
  String entriesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries deleted',
      one: '1 entry deleted',
    );
    return '$_temp0';
  }

  @override
  String get widgetAmounts => 'Amounts on home screen widgets';

  @override
  String get widgetAmountsHide => 'Hide';

  @override
  String get widgetAmountsShow => 'Show';

  @override
  String get introSetting => 'Logo animation when the app opens';

  @override
  String get introPlay => 'Play it';

  @override
  String get introSkip => 'Skip it';

  @override
  String get widgetAmountsNote =>
      'Anyone who sees the home screen can read what is shown there, without the PIN. Names are shown even when amounts are hidden.';

  @override
  String get addWidgets => 'Add widgets to the home screen';

  @override
  String get addWidgetsNote =>
      'Pick a widget, then the phone asks where to put it.';

  @override
  String get addWidget => 'Add';

  @override
  String get addWidgetAsked => 'Say yes on the phone\'s own box to place it.';

  @override
  String get addWidgetNo =>
      'This phone\'s home screen cannot add it from here. Press and hold an empty place on the home screen, tap Widgets, and look for Cash Book.';

  @override
  String get notices => 'Notifications';

  @override
  String get noticesNote =>
      'None of them shows an amount. On the lock screen each one only says: Unlock to see this.';

  @override
  String get noticeTest => 'Send a test notification';

  @override
  String get noticeTestTitle => 'Test notification';

  @override
  String get noticeTestText =>
      'If you hear and feel this, notifications are working.';

  @override
  String get noticeReminderAt => 'Remind me at';

  @override
  String get noticeCashAt => 'Cash reminder at';

  @override
  String get notice1 => 'Backup failed at night';

  @override
  String get notice2 => 'No backup for 3 days';

  @override
  String get notice3 => 'Backup done (quiet)';

  @override
  String get notice4 => 'Daily reminder to write entries';

  @override
  String get notice5 => 'Repeat entry added';

  @override
  String get notice6 => 'Repeat entry due tomorrow';

  @override
  String get notice7 => 'New version ready';

  @override
  String get notice8 => 'Entries will be erased soon';

  @override
  String get notice9 => 'PDF or Excel ready';

  @override
  String get notice10 => 'Import finished';

  @override
  String get notice11 => 'Month is over';

  @override
  String get notice12 => 'Count your cash';

  @override
  String get notice13 => 'Account went below zero';

  @override
  String get backupWhere => 'Where to back up';

  @override
  String get backupDrive => 'Google Drive';

  @override
  String get backupPhone => 'This phone';

  @override
  String get backupBoth => 'Both';

  @override
  String get backupPhoneWarn =>
      'If the phone is lost, this backup is lost too.';

  @override
  String get phoneFolderTitle => 'Backup in a folder on this phone';

  @override
  String get phoneFolderHelp =>
      'Every night a copy is saved in the folder you choose. The last 7 nights are kept.';

  @override
  String get phoneFolderNone => 'No folder chosen yet.';

  @override
  String get phoneFolderChoose => 'Choose a folder';

  @override
  String get phoneFolderChange => 'Choose another folder';

  @override
  String get phoneFolderSaved => 'Saved on this phone.';

  @override
  String get phoneFolderBackUp => 'Back up now to this folder';

  @override
  String get phoneFolderRestore => 'Restore from this folder';

  @override
  String get phoneFolderEmpty => 'There are no backups in this folder yet.';

  @override
  String get phoneFolderProblem =>
      'The folder did not accept the backup. Choose it again.';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutMadeBy => 'Made by Syed Musid, for Abul Hassan.';

  @override
  String get aboutFree => 'Free, with no ads and no sign-up.';

  @override
  String get aboutData =>
      'Your cash book stays on this phone and in your own backups.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get voiceTyping => 'Voice typing language';

  @override
  String get voiceEnglish => 'English';

  @override
  String get voiceUrdu => 'Urdu (اردو)';

  @override
  String pinWait(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return 'Too many wrong tries. Wait $_temp0.';
  }

  @override
  String get transferOtherToo =>
      'For a transfer, its entry in the other account is deleted too.';

  @override
  String get menu => 'Menu';

  @override
  String get transactionNames => 'Transaction names';

  @override
  String get transactionNamesHelp =>
      'These names are suggested while you type an entry.';

  @override
  String get newName => 'New name';

  @override
  String get renameName => 'Rename';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameTaken => 'That name is already in this list';

  @override
  String deleteNameAsk(String name) {
    return 'Delete the name $name? It will not be suggested any more. Entries that use it stay as they are.';
  }

  @override
  String get backupAndRestore => 'Backup and Restore';

  @override
  String get accountSummary => 'Account Summary';

  @override
  String get calendar => 'Calendar';

  @override
  String get groups => 'گروپ';

  @override
  String get newGroup => 'نیا گروپ';

  @override
  String get editGroup => 'گروپ بدلیں';

  @override
  String get groupName => 'گروپ کا نام';

  @override
  String get groupAccounts => 'اس گروپ کے کھاتے';

  @override
  String inGroup(String group) {
    return '$group میں';
  }

  @override
  String deleteGroupAsk(String name) {
    return 'کیا گروپ $name مٹا دیں؟ اس کے کھاتے اور اندراجات جوں کے توں رہیں گے۔';
  }

  @override
  String get noGroups =>
      'ابھی کوئی گروپ نہیں۔ کچھ کھاتوں کا جمع حساب دیکھنے کے لیے گروپ بنائیں۔';

  @override
  String get grandTotal => 'کل میزان';

  @override
  String get moveGroup => 'دبائے رکھیں اور کھینچ کر ہلائیں';

  @override
  String get pinAccount => 'پن کریں';

  @override
  String get unpinAccount => 'پن ہٹائیں';

  @override
  String get accountColor => 'رنگ';

  @override
  String get accountIcon => 'نشان';

  @override
  String get lookNone => 'کوئی نہیں';

  @override
  String get openOn => 'کیش بک کس منظر پر کھلے';

  @override
  String get summaryHelp => 'Tap an account to open it.';

  @override
  String get transfer => 'Transfer';

  @override
  String get transferFrom => 'From';

  @override
  String get transferTo => 'To';

  @override
  String get transferAmount => 'Amount';

  @override
  String get chooseAccount => 'Choose the other account first';

  @override
  String get needTwoAccounts =>
      'A transfer needs two accounts. Add another one in Accounts.';

  @override
  String transferToWords(String account) {
    return 'Transfer to $account';
  }

  @override
  String transferFromWords(String account) {
    return 'Transfer from $account';
  }

  @override
  String transferSaved(String amount) {
    return '$amount transferred';
  }

  @override
  String get changeTransferAsk =>
      'This changes the entries in both accounts. Save the changes?';

  @override
  String get deleteTransfer => 'Delete this transfer';

  @override
  String deleteTransferAsk(String amount) {
    return 'Delete this transfer of $amount? The entries in both accounts go to Deleted Transactions for 30 days.';
  }

  @override
  String get transferDeleted => 'Transfer deleted';

  @override
  String get cashCalculator => 'Cash Calculator';

  @override
  String noteCount(int value) {
    return 'How many of ₹$value';
  }

  @override
  String get clear => 'Clear';

  @override
  String get clearCountsAsk => 'Empty all the counts?';

  @override
  String get useAsIncome => 'Use as Income';

  @override
  String get useAsExpense => 'Use as Expense';

  @override
  String get deletedTransactions => 'Deleted Transactions';

  @override
  String get binHelp =>
      'Deleted entries are erased after 30 days. They are not counted in any total.';

  @override
  String get binEmpty => 'Nothing has been deleted';

  @override
  String get restore => 'Restore';

  @override
  String get deleteForever => 'Delete forever';

  @override
  String deleteForeverAsk(String amount) {
    return 'Delete $amount forever? It cannot be brought back.';
  }

  @override
  String deleteTransferForeverAsk(String amount) {
    return 'Delete this transfer of $amount forever? Both entries go, and cannot be brought back.';
  }

  @override
  String get emptyBin => 'Empty bin';

  @override
  String get emptyBinAsk =>
      'Delete everything here forever? It cannot be brought back.';

  @override
  String get entryRestored => 'Restored';

  @override
  String binAccount(String account) {
    return 'Account: $account';
  }
}
