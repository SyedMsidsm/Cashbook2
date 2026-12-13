// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Abul Hassan\'s Cash Book';

  @override
  String get pinMake => 'Make a 4-digit PIN';

  @override
  String get pinAgain => 'Type the PIN again';

  @override
  String get pinNoMatch => 'The two PINs don\'t match. Try again.';

  @override
  String get pinEnter => 'Enter your PIN';

  @override
  String get pinWrong => 'Wrong PIN. Try again.';

  @override
  String get pinForgot => 'Forgot PIN?';

  @override
  String get fpUse => 'Use fingerprint';

  @override
  String get fpReasonOpen =>
      'Touch the fingerprint sensor to open your cash book';

  @override
  String get fpReasonForgot => 'Touch the fingerprint sensor to make a new PIN';

  @override
  String get fpNone =>
      'Add a fingerprint in the phone\'s settings first, then tap Forgot PIN? again.';

  @override
  String get deleteKey => 'Delete the last number';

  @override
  String get noEntries => 'No entries in this period';

  @override
  String get openError =>
      'The cash book could not be opened. Close the app and open it again.';

  @override
  String get accounts => 'Accounts';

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
  String get newAccount => 'New account';

  @override
  String get renameAccount => 'Rename account';

  @override
  String get accountName => 'Account name';

  @override
  String get rename => 'Rename';

  @override
  String get delete => 'Delete';

  @override
  String get keep => 'Keep';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String deleteAccountAsk(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Delete $name? Its $count entries go to Deleted Transactions for 30 days.',
      one:
          'Delete $name? Its 1 entry goes to Deleted Transactions for 30 days.',
      zero: 'Delete $name? It has no entries.',
    );
    return '$_temp0';
  }

  @override
  String get periodAll => 'All';

  @override
  String get periodDaily => 'Daily';

  @override
  String get periodWeekly => 'Weekly';

  @override
  String get periodMonthly => 'Monthly';

  @override
  String get periodYearly => 'Yearly';

  @override
  String get allEntries => 'All entries';

  @override
  String get today => 'Today';

  @override
  String get earlier => 'Earlier';

  @override
  String get later => 'Later';

  @override
  String get columnDate => 'Date';

  @override
  String get income => 'Income';

  @override
  String get expense => 'Expense';

  @override
  String get totalIncome => 'Total Income';

  @override
  String get totalExpense => 'Total Expense';

  @override
  String get balance => 'Balance';

  @override
  String get searchEntries => 'Search entries';

  @override
  String get forgetSearch => 'Remove this old search';

  @override
  String get noMatch => 'No entries match';

  @override
  String get amountFirst => 'Enter an amount first';

  @override
  String get amountWrong => 'Check the amount';

  @override
  String get saveError => 'It could not be saved. Try again.';

  @override
  String savedIncome(String amount) {
    return '$amount saved as income';
  }

  @override
  String savedExpense(String amount) {
    return '$amount saved as an expense';
  }

  @override
  String get search => 'Search';

  @override
  String savedInAccount(String saved, String account) {
    return '$saved, in $account';
  }

  @override
  String get deleteEntry => 'Delete this entry';

  @override
  String deleteEntryAsk(String details, String amount) {
    return 'Delete $details ($amount)? It goes to Deleted Transactions for 30 days.';
  }

  @override
  String get entryDeleted => 'Entry deleted';

  @override
  String get notes => 'Notes';

  @override
  String get speakNotes => 'Speak the notes';

  @override
  String get noVoice => 'This phone has no voice typing';

  @override
  String get descriptionCategory => 'Description / Category';

  @override
  String get addBills => 'Add Bills';

  @override
  String get addItems => 'Add Items';

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get noPhoto => 'The photo could not be added';

  @override
  String billNumber(int number) {
    return 'Bill $number';
  }

  @override
  String get deleteBill => 'Delete this bill';

  @override
  String get deleteBillAsk => 'Delete this bill photo?';

  @override
  String get items => 'Items';

  @override
  String get item => 'Item';

  @override
  String get addLine => 'Add a line';

  @override
  String get deleteLine => 'Delete this line';

  @override
  String deleteLineAsk(String name) {
    return 'Delete the line $name?';
  }

  @override
  String itemsTotalIs(String amount) {
    return 'Total $amount';
  }

  @override
  String get useTotal => 'Use the total';

  @override
  String get calculator => 'Calculator';

  @override
  String get typeSum => 'Type a sum';

  @override
  String get sumHelp => 'Type numbers with + − × ÷';

  @override
  String get useAmount => 'Use this amount';

  @override
  String get dayBefore => 'Day before';

  @override
  String get dayAfter => 'Next day';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get saveExit => 'Save and exit';

  @override
  String get saveContinue => 'Save and continue';

  @override
  String get deleteError => 'It could not be deleted. Try again.';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get fromPhotos => 'From the phone\'s photos';

  @override
  String get leaveAsk => 'Leave without saving? What you typed will be lost.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get leave => 'Leave';

  @override
  String get pdfExport => 'PDF export';

  @override
  String get excelExport => 'Export to Excel';

  @override
  String get thisPeriod => 'This period';

  @override
  String get pickDates => 'Pick dates';

  @override
  String get nothingToExport => 'No entries in these dates';

  @override
  String get makingFile => 'Making the file…';

  @override
  String get exportError => 'The file could not be made. Try again.';

  @override
  String get importTitle => 'Import old entries';

  @override
  String get stepFile => 'File';

  @override
  String get stepColumns => 'Columns';

  @override
  String get stepCheck => 'Check';

  @override
  String get stepDone => 'Done';

  @override
  String stepOf(int number, String name) {
    return 'Step $number of 4: $name';
  }

  @override
  String get importInto => 'Import into';

  @override
  String get importHelp =>
      'Choose an Excel (.xlsx) or CSV file with the old entries, for example one saved from the old app. Nothing is added until you tap Import.';

  @override
  String get chooseFile => 'Choose file';

  @override
  String get fileEmpty => 'This file has nothing in it';

  @override
  String get fileOldFormat =>
      'This is an old .xls file, or it has a password. Save it as .xlsx or CSV, then choose it again.';

  @override
  String get fileTooBig => 'This file is too big';

  @override
  String get fileUnreadable =>
      'This file could not be read. Choose an Excel (.xlsx) or CSV file.';

  @override
  String get next => 'Next';

  @override
  String get matchHelp =>
      'Check what each column is. Change any that is wrong.';

  @override
  String get sheet => 'Sheet';

  @override
  String columnNumber(int number) {
    return 'Column $number';
  }

  @override
  String forExample(String value) {
    return 'for example $value';
  }

  @override
  String get fieldTime => 'Time';

  @override
  String get fieldType => 'Income or Expense';

  @override
  String get fieldAmount => 'Amount';

  @override
  String get fieldSkip => 'Leave out';

  @override
  String get needDateAmount => 'Choose the Date column and an amount column.';

  @override
  String get rowReady => 'Ready';

  @override
  String get rowNeedsLook => 'Need a look';

  @override
  String get rowDuplicate => 'Already here';

  @override
  String get checkHelp =>
      'Only Ready lines are imported. For lines that need a look, correct the file and import it again: what is already here is skipped.';

  @override
  String rowNumber(int number) {
    return 'Row $number';
  }

  @override
  String get problemDate => 'the date cannot be read';

  @override
  String get problemAmount => 'the amount cannot be read';

  @override
  String get problemType => 'income or expense is not clear';

  @override
  String importCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count entries',
      one: 'Import 1 entry',
      zero: 'Nothing to import',
    );
    return '$_temp0';
  }

  @override
  String importedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries imported',
      one: '1 entry imported',
    );
    return '$_temp0';
  }

  @override
  String leftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines need a look and were left out.',
      one: '1 line needs a look and was left out.',
    );
    return '$_temp0';
  }

  @override
  String get done => 'Done';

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
  String get groups => 'Groups';

  @override
  String get newGroup => 'New group';

  @override
  String get editGroup => 'Edit group';

  @override
  String get groupName => 'Group name';

  @override
  String get groupAccounts => 'Accounts in this group';

  @override
  String inGroup(String group) {
    return 'in $group';
  }

  @override
  String deleteGroupAsk(String name) {
    return 'Delete the group $name? Its accounts and entries stay as they are.';
  }

  @override
  String get noGroups =>
      'No groups yet. Make one to see some accounts added together.';

  @override
  String get grandTotal => 'Grand total';

  @override
  String get moveGroup => 'Hold and drag to move';

  @override
  String get pinAccount => 'Pin';

  @override
  String get unpinAccount => 'Unpin';

  @override
  String get accountColor => 'Color';

  @override
  String get accountIcon => 'Icon';

  @override
  String get lookNone => 'None';

  @override
  String get openOn => 'Open the cash book on';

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
