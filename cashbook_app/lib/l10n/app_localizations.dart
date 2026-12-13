import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ur'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Abul Hassan\'s Cash Book'**
  String get appName;

  /// No description provided for @pinMake.
  ///
  /// In en, this message translates to:
  /// **'Make a 4-digit PIN'**
  String get pinMake;

  /// No description provided for @pinAgain.
  ///
  /// In en, this message translates to:
  /// **'Type the PIN again'**
  String get pinAgain;

  /// No description provided for @pinNoMatch.
  ///
  /// In en, this message translates to:
  /// **'The two PINs don\'t match. Try again.'**
  String get pinNoMatch;

  /// No description provided for @pinEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get pinEnter;

  /// No description provided for @pinWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN. Try again.'**
  String get pinWrong;

  /// No description provided for @pinForgot.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get pinForgot;

  /// No description provided for @fpUse.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint'**
  String get fpUse;

  /// No description provided for @fpReasonOpen.
  ///
  /// In en, this message translates to:
  /// **'Touch the fingerprint sensor to open your cash book'**
  String get fpReasonOpen;

  /// No description provided for @fpReasonForgot.
  ///
  /// In en, this message translates to:
  /// **'Touch the fingerprint sensor to make a new PIN'**
  String get fpReasonForgot;

  /// No description provided for @fpNone.
  ///
  /// In en, this message translates to:
  /// **'Add a fingerprint in the phone\'s settings first, then tap Forgot PIN? again.'**
  String get fpNone;

  /// No description provided for @deleteKey.
  ///
  /// In en, this message translates to:
  /// **'Delete the last number'**
  String get deleteKey;

  /// No description provided for @noEntries.
  ///
  /// In en, this message translates to:
  /// **'No entries in this period'**
  String get noEntries;

  /// No description provided for @openError.
  ///
  /// In en, this message translates to:
  /// **'The cash book could not be opened. Close the app and open it again.'**
  String get openError;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @repeatNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get repeatNever;

  /// No description provided for @repeatDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get repeatDay;

  /// No description provided for @repeatWeek.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get repeatWeek;

  /// No description provided for @repeatMonth.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get repeatMonth;

  /// No description provided for @repeatOnDay.
  ///
  /// In en, this message translates to:
  /// **'On day'**
  String get repeatOnDay;

  /// No description provided for @repeatShortMonths.
  ///
  /// In en, this message translates to:
  /// **'A shorter month uses its last day.'**
  String get repeatShortMonths;

  /// No description provided for @repeatEntries.
  ///
  /// In en, this message translates to:
  /// **'Repeat entries'**
  String get repeatEntries;

  /// No description provided for @noRepeats.
  ///
  /// In en, this message translates to:
  /// **'No repeat entries yet. Choose Repeat when you add an entry.'**
  String get noRepeats;

  /// No description provided for @repeatsHelp.
  ///
  /// In en, this message translates to:
  /// **'A due entry is added when you open the app, dated the day it was due.'**
  String get repeatsHelp;

  /// No description provided for @repeatPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get repeatPaused;

  /// No description provided for @repeatPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get repeatPause;

  /// No description provided for @repeatResume.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get repeatResume;

  /// No description provided for @editRepeat.
  ///
  /// In en, this message translates to:
  /// **'Edit repeat'**
  String get editRepeat;

  /// No description provided for @repeatMark.
  ///
  /// In en, this message translates to:
  /// **'Repeat entry'**
  String get repeatMark;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @repeatMonthOn.
  ///
  /// In en, this message translates to:
  /// **'Every month on day {day}'**
  String repeatMonthOn(int day);

  /// No description provided for @repeatNext.
  ///
  /// In en, this message translates to:
  /// **'Next: {date}'**
  String repeatNext(String date);

  /// No description provided for @deleteRepeatAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete the repeat “{words}”? Entries it already made stay.'**
  String deleteRepeatAsk(String words);

  /// No description provided for @savedRepeats.
  ///
  /// In en, this message translates to:
  /// **'{saved}. Repeats next on {date}.'**
  String savedRepeats(String saved, String date);

  /// No description provided for @newAccount.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get newAccount;

  /// No description provided for @renameAccount.
  ///
  /// In en, this message translates to:
  /// **'Rename account'**
  String get renameAccount;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountName;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @deleteAccountAsk.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Delete {name}? It has no entries.} =1{Delete {name}? Its 1 entry goes to Deleted Transactions for 30 days.} other{Delete {name}? Its {count} entries go to Deleted Transactions for 30 days.}}'**
  String deleteAccountAsk(String name, int count);

  /// No description provided for @periodAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get periodAll;

  /// No description provided for @periodDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get periodDaily;

  /// No description provided for @periodWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get periodWeekly;

  /// No description provided for @periodMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get periodMonthly;

  /// No description provided for @periodYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get periodYearly;

  /// No description provided for @allEntries.
  ///
  /// In en, this message translates to:
  /// **'All entries'**
  String get allEntries;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @earlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get earlier;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @columnDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get columnDate;

  /// No description provided for @income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income;

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @totalIncome.
  ///
  /// In en, this message translates to:
  /// **'Total Income'**
  String get totalIncome;

  /// No description provided for @totalExpense.
  ///
  /// In en, this message translates to:
  /// **'Total Expense'**
  String get totalExpense;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @searchEntries.
  ///
  /// In en, this message translates to:
  /// **'Search entries'**
  String get searchEntries;

  /// No description provided for @forgetSearch.
  ///
  /// In en, this message translates to:
  /// **'Remove this old search'**
  String get forgetSearch;

  /// No description provided for @noMatch.
  ///
  /// In en, this message translates to:
  /// **'No entries match'**
  String get noMatch;

  /// No description provided for @amountFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount first'**
  String get amountFirst;

  /// No description provided for @amountWrong.
  ///
  /// In en, this message translates to:
  /// **'Check the amount'**
  String get amountWrong;

  /// No description provided for @saveError.
  ///
  /// In en, this message translates to:
  /// **'It could not be saved. Try again.'**
  String get saveError;

  /// No description provided for @savedIncome.
  ///
  /// In en, this message translates to:
  /// **'{amount} saved as income'**
  String savedIncome(String amount);

  /// No description provided for @savedExpense.
  ///
  /// In en, this message translates to:
  /// **'{amount} saved as an expense'**
  String savedExpense(String amount);

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @savedInAccount.
  ///
  /// In en, this message translates to:
  /// **'{saved}, in {account}'**
  String savedInAccount(String saved, String account);

  /// No description provided for @deleteEntry.
  ///
  /// In en, this message translates to:
  /// **'Delete this entry'**
  String get deleteEntry;

  /// No description provided for @deleteEntryAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete {details} ({amount})? It goes to Deleted Transactions for 30 days.'**
  String deleteEntryAsk(String details, String amount);

  /// No description provided for @entryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get entryDeleted;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @speakNotes.
  ///
  /// In en, this message translates to:
  /// **'Speak the notes'**
  String get speakNotes;

  /// No description provided for @noVoice.
  ///
  /// In en, this message translates to:
  /// **'This phone has no voice typing'**
  String get noVoice;

  /// No description provided for @descriptionCategory.
  ///
  /// In en, this message translates to:
  /// **'Description / Category'**
  String get descriptionCategory;

  /// No description provided for @addBills.
  ///
  /// In en, this message translates to:
  /// **'Add Bills'**
  String get addBills;

  /// No description provided for @addItems.
  ///
  /// In en, this message translates to:
  /// **'Add Items'**
  String get addItems;

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemCount(int count);

  /// No description provided for @noPhoto.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be added'**
  String get noPhoto;

  /// No description provided for @billNumber.
  ///
  /// In en, this message translates to:
  /// **'Bill {number}'**
  String billNumber(int number);

  /// No description provided for @deleteBill.
  ///
  /// In en, this message translates to:
  /// **'Delete this bill'**
  String get deleteBill;

  /// No description provided for @deleteBillAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete this bill photo?'**
  String get deleteBillAsk;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// No description provided for @item.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get item;

  /// No description provided for @addLine.
  ///
  /// In en, this message translates to:
  /// **'Add a line'**
  String get addLine;

  /// No description provided for @deleteLine.
  ///
  /// In en, this message translates to:
  /// **'Delete this line'**
  String get deleteLine;

  /// No description provided for @deleteLineAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete the line {name}?'**
  String deleteLineAsk(String name);

  /// No description provided for @itemsTotalIs.
  ///
  /// In en, this message translates to:
  /// **'Total {amount}'**
  String itemsTotalIs(String amount);

  /// No description provided for @useTotal.
  ///
  /// In en, this message translates to:
  /// **'Use the total'**
  String get useTotal;

  /// No description provided for @calculator.
  ///
  /// In en, this message translates to:
  /// **'Calculator'**
  String get calculator;

  /// No description provided for @typeSum.
  ///
  /// In en, this message translates to:
  /// **'Type a sum'**
  String get typeSum;

  /// No description provided for @sumHelp.
  ///
  /// In en, this message translates to:
  /// **'Type numbers with + − × ÷'**
  String get sumHelp;

  /// No description provided for @useAmount.
  ///
  /// In en, this message translates to:
  /// **'Use this amount'**
  String get useAmount;

  /// No description provided for @dayBefore.
  ///
  /// In en, this message translates to:
  /// **'Day before'**
  String get dayBefore;

  /// No description provided for @dayAfter.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get dayAfter;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get pickDate;

  /// No description provided for @saveExit.
  ///
  /// In en, this message translates to:
  /// **'Save and exit'**
  String get saveExit;

  /// No description provided for @saveContinue.
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get saveContinue;

  /// No description provided for @deleteError.
  ///
  /// In en, this message translates to:
  /// **'It could not be deleted. Try again.'**
  String get deleteError;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @fromPhotos.
  ///
  /// In en, this message translates to:
  /// **'From the phone\'s photos'**
  String get fromPhotos;

  /// No description provided for @leaveAsk.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving? What you typed will be lost.'**
  String get leaveAsk;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @pdfExport.
  ///
  /// In en, this message translates to:
  /// **'PDF export'**
  String get pdfExport;

  /// No description provided for @excelExport.
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get excelExport;

  /// No description provided for @thisPeriod.
  ///
  /// In en, this message translates to:
  /// **'This period'**
  String get thisPeriod;

  /// No description provided for @pickDates.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get pickDates;

  /// No description provided for @nothingToExport.
  ///
  /// In en, this message translates to:
  /// **'No entries in these dates'**
  String get nothingToExport;

  /// No description provided for @makingFile.
  ///
  /// In en, this message translates to:
  /// **'Making the file…'**
  String get makingFile;

  /// No description provided for @exportError.
  ///
  /// In en, this message translates to:
  /// **'The file could not be made. Try again.'**
  String get exportError;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import old entries'**
  String get importTitle;

  /// No description provided for @stepFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get stepFile;

  /// No description provided for @stepColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get stepColumns;

  /// No description provided for @stepCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get stepCheck;

  /// No description provided for @stepDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get stepDone;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {number} of 4: {name}'**
  String stepOf(int number, String name);

  /// No description provided for @importInto.
  ///
  /// In en, this message translates to:
  /// **'Import into'**
  String get importInto;

  /// No description provided for @importHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose an Excel (.xlsx) or CSV file with the old entries, for example one saved from the old app. Nothing is added until you tap Import.'**
  String get importHelp;

  /// No description provided for @chooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get chooseFile;

  /// No description provided for @fileEmpty.
  ///
  /// In en, this message translates to:
  /// **'This file has nothing in it'**
  String get fileEmpty;

  /// No description provided for @fileOldFormat.
  ///
  /// In en, this message translates to:
  /// **'This is an old .xls file, or it has a password. Save it as .xlsx or CSV, then choose it again.'**
  String get fileOldFormat;

  /// No description provided for @fileTooBig.
  ///
  /// In en, this message translates to:
  /// **'This file is too big'**
  String get fileTooBig;

  /// No description provided for @fileUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read. Choose an Excel (.xlsx) or CSV file.'**
  String get fileUnreadable;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @matchHelp.
  ///
  /// In en, this message translates to:
  /// **'Check what each column is. Change any that is wrong.'**
  String get matchHelp;

  /// No description provided for @sheet.
  ///
  /// In en, this message translates to:
  /// **'Sheet'**
  String get sheet;

  /// No description provided for @columnNumber.
  ///
  /// In en, this message translates to:
  /// **'Column {number}'**
  String columnNumber(int number);

  /// No description provided for @forExample.
  ///
  /// In en, this message translates to:
  /// **'for example {value}'**
  String forExample(String value);

  /// No description provided for @fieldTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get fieldTime;

  /// No description provided for @fieldType.
  ///
  /// In en, this message translates to:
  /// **'Income or Expense'**
  String get fieldType;

  /// No description provided for @fieldAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get fieldAmount;

  /// No description provided for @fieldSkip.
  ///
  /// In en, this message translates to:
  /// **'Leave out'**
  String get fieldSkip;

  /// No description provided for @needDateAmount.
  ///
  /// In en, this message translates to:
  /// **'Choose the Date column and an amount column.'**
  String get needDateAmount;

  /// No description provided for @rowReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get rowReady;

  /// No description provided for @rowNeedsLook.
  ///
  /// In en, this message translates to:
  /// **'Need a look'**
  String get rowNeedsLook;

  /// No description provided for @rowDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Already here'**
  String get rowDuplicate;

  /// No description provided for @checkHelp.
  ///
  /// In en, this message translates to:
  /// **'Only Ready lines are imported. For lines that need a look, correct the file and import it again: what is already here is skipped.'**
  String get checkHelp;

  /// No description provided for @rowNumber.
  ///
  /// In en, this message translates to:
  /// **'Row {number}'**
  String rowNumber(int number);

  /// No description provided for @problemDate.
  ///
  /// In en, this message translates to:
  /// **'the date cannot be read'**
  String get problemDate;

  /// No description provided for @problemAmount.
  ///
  /// In en, this message translates to:
  /// **'the amount cannot be read'**
  String get problemAmount;

  /// No description provided for @problemType.
  ///
  /// In en, this message translates to:
  /// **'income or expense is not clear'**
  String get problemType;

  /// No description provided for @importCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to import} =1{Import 1 entry} other{Import {count} entries}}'**
  String importCount(int count);

  /// No description provided for @importedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry imported} other{{count} entries imported}}'**
  String importedCount(int count);

  /// No description provided for @leftOut.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line needs a look and was left out.} other{{count} lines need a look and were left out.}}'**
  String leftOut(int count);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themePhone.
  ///
  /// In en, this message translates to:
  /// **'Same as phone'**
  String get themePhone;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @sizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get sizeSmall;

  /// No description provided for @sizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get sizeMedium;

  /// No description provided for @sizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get sizeLarge;

  /// No description provided for @sizeExtraLarge.
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get sizeExtraLarge;

  /// No description provided for @lockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock again after being away'**
  String get lockAfter;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String minutes(int count);

  /// No description provided for @neverBackedUp.
  ///
  /// In en, this message translates to:
  /// **'Not backed up yet'**
  String get neverBackedUp;

  /// No description provided for @lastBackup.
  ///
  /// In en, this message translates to:
  /// **'Last backup: {when}'**
  String lastBackup(String when);

  /// No description provided for @backUpNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backUpNow;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be saved. Try again.'**
  String get backupFailed;

  /// No description provided for @restoreAsk.
  ///
  /// In en, this message translates to:
  /// **'Replace everything in this app with the backup made on {when}? It has {accounts, plural, =1{1 account} other{{accounts} accounts}} and {entries, plural, =1{1 entry} other{{entries} entries}}. What is in the app now will be gone.'**
  String restoreAsk(String when, int accounts, int entries);

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @restored.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get restored;

  /// No description provided for @notABackup.
  ///
  /// In en, this message translates to:
  /// **'This file is not a Cash Book backup, or it is damaged'**
  String get notABackup;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be restored. Nothing was changed.'**
  String get restoreFailed;

  /// No description provided for @driveBackup.
  ///
  /// In en, this message translates to:
  /// **'Google Drive backup'**
  String get driveBackup;

  /// No description provided for @driveHelp.
  ///
  /// In en, this message translates to:
  /// **'Every night, around 2, if anything has changed, your cash book as you last left it is saved to your own Google Drive. The last 30 backups are kept. The app uses the internet only for this and to look for new versions of the app.'**
  String get driveHelp;

  /// No description provided for @driveNone.
  ///
  /// In en, this message translates to:
  /// **'No Google account connected'**
  String get driveNone;

  /// No description provided for @driveConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected: {account}'**
  String driveConnected(String account);

  /// No description provided for @googleAccount.
  ///
  /// In en, this message translates to:
  /// **'Google account'**
  String get googleAccount;

  /// No description provided for @driveConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Google account'**
  String get driveConnect;

  /// No description provided for @driveSaved.
  ///
  /// In en, this message translates to:
  /// **'Backed up to Google Drive'**
  String get driveSaved;

  /// No description provided for @driveRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from Drive'**
  String get driveRestore;

  /// No description provided for @changeAccount.
  ///
  /// In en, this message translates to:
  /// **'Change account'**
  String get changeAccount;

  /// No description provided for @batteryHelp.
  ///
  /// In en, this message translates to:
  /// **'A Samsung phone may stop the app at night. Open the battery settings and remove the limit for Cash Book.'**
  String get batteryHelp;

  /// No description provided for @batterySettings.
  ///
  /// In en, this message translates to:
  /// **'Open battery settings'**
  String get batterySettings;

  /// No description provided for @driveNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet. Try again when there is a connection.'**
  String get driveNoInternet;

  /// No description provided for @driveSignIn.
  ///
  /// In en, this message translates to:
  /// **'Google did not give permission. Connect the account again.'**
  String get driveSignIn;

  /// No description provided for @driveRefused.
  ///
  /// In en, this message translates to:
  /// **'Google Drive did not accept it. Is the Drive full?'**
  String get driveRefused;

  /// No description provided for @driveNotFound.
  ///
  /// In en, this message translates to:
  /// **'That backup is no longer in Drive.'**
  String get driveNotFound;

  /// No description provided for @driveError.
  ///
  /// In en, this message translates to:
  /// **'Google Drive had a problem. Try again later.'**
  String get driveError;

  /// No description provided for @driveEmpty.
  ///
  /// In en, this message translates to:
  /// **'There is no backup in Drive yet'**
  String get driveEmpty;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @fileBackup.
  ///
  /// In en, this message translates to:
  /// **'Copy as a file'**
  String get fileBackup;

  /// No description provided for @fileBackupHelp.
  ///
  /// In en, this message translates to:
  /// **'Save a backup file on this phone, or restore from one. This needs no account.'**
  String get fileBackupHelp;

  /// No description provided for @neverSaved.
  ///
  /// In en, this message translates to:
  /// **'No copy saved yet'**
  String get neverSaved;

  /// No description provided for @lastSaved.
  ///
  /// In en, this message translates to:
  /// **'Last copy: {when}'**
  String lastSaved(String when);

  /// No description provided for @saveACopy.
  ///
  /// In en, this message translates to:
  /// **'Save a copy'**
  String get saveACopy;

  /// No description provided for @restoreFile.
  ///
  /// In en, this message translates to:
  /// **'Restore from a file'**
  String get restoreFile;

  /// No description provided for @selectEntries.
  ///
  /// In en, this message translates to:
  /// **'Select entries'**
  String get selectEntries;

  /// No description provided for @stopSelecting.
  ///
  /// In en, this message translates to:
  /// **'Stop selecting'**
  String get stopSelecting;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @selectNone.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get selectNone;

  /// No description provided for @deleteEntriesAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete {count, plural, =1{1 entry? It goes} other{{count} entries? They go}} to Deleted Transactions for 30 days.'**
  String deleteEntriesAsk(int count);

  /// No description provided for @entriesDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry deleted} other{{count} entries deleted}}'**
  String entriesDeleted(int count);

  /// No description provided for @widgetAmounts.
  ///
  /// In en, this message translates to:
  /// **'Amounts on home screen widgets'**
  String get widgetAmounts;

  /// No description provided for @widgetAmountsHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get widgetAmountsHide;

  /// No description provided for @widgetAmountsShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get widgetAmountsShow;

  /// No description provided for @introSetting.
  ///
  /// In en, this message translates to:
  /// **'Logo animation when the app opens'**
  String get introSetting;

  /// No description provided for @introPlay.
  ///
  /// In en, this message translates to:
  /// **'Play it'**
  String get introPlay;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip it'**
  String get introSkip;

  /// No description provided for @widgetAmountsNote.
  ///
  /// In en, this message translates to:
  /// **'Anyone who sees the home screen can read what is shown there, without the PIN. Names are shown even when amounts are hidden.'**
  String get widgetAmountsNote;

  /// No description provided for @addWidgets.
  ///
  /// In en, this message translates to:
  /// **'Add widgets to the home screen'**
  String get addWidgets;

  /// No description provided for @addWidgetsNote.
  ///
  /// In en, this message translates to:
  /// **'Pick a widget, then the phone asks where to put it.'**
  String get addWidgetsNote;

  /// No description provided for @addWidget.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addWidget;

  /// No description provided for @addWidgetAsked.
  ///
  /// In en, this message translates to:
  /// **'Say yes on the phone\'s own box to place it.'**
  String get addWidgetAsked;

  /// No description provided for @addWidgetNo.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s home screen cannot add it from here. Press and hold an empty place on the home screen, tap Widgets, and look for Cash Book.'**
  String get addWidgetNo;

  /// No description provided for @notices.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notices;

  /// No description provided for @noticesNote.
  ///
  /// In en, this message translates to:
  /// **'None of them shows an amount. On the lock screen each one only says: Unlock to see this.'**
  String get noticesNote;

  /// No description provided for @noticeTest.
  ///
  /// In en, this message translates to:
  /// **'Send a test notification'**
  String get noticeTest;

  /// No description provided for @noticeTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test notification'**
  String get noticeTestTitle;

  /// No description provided for @noticeTestText.
  ///
  /// In en, this message translates to:
  /// **'If you hear and feel this, notifications are working.'**
  String get noticeTestText;

  /// No description provided for @noticeReminderAt.
  ///
  /// In en, this message translates to:
  /// **'Remind me at'**
  String get noticeReminderAt;

  /// No description provided for @noticeCashAt.
  ///
  /// In en, this message translates to:
  /// **'Cash reminder at'**
  String get noticeCashAt;

  /// No description provided for @notice1.
  ///
  /// In en, this message translates to:
  /// **'Backup failed at night'**
  String get notice1;

  /// No description provided for @notice2.
  ///
  /// In en, this message translates to:
  /// **'No backup for 3 days'**
  String get notice2;

  /// No description provided for @notice3.
  ///
  /// In en, this message translates to:
  /// **'Backup done (quiet)'**
  String get notice3;

  /// No description provided for @notice4.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder to write entries'**
  String get notice4;

  /// No description provided for @notice5.
  ///
  /// In en, this message translates to:
  /// **'Repeat entry added'**
  String get notice5;

  /// No description provided for @notice6.
  ///
  /// In en, this message translates to:
  /// **'Repeat entry due tomorrow'**
  String get notice6;

  /// No description provided for @notice7.
  ///
  /// In en, this message translates to:
  /// **'New version ready'**
  String get notice7;

  /// No description provided for @notice8.
  ///
  /// In en, this message translates to:
  /// **'Entries will be erased soon'**
  String get notice8;

  /// No description provided for @notice9.
  ///
  /// In en, this message translates to:
  /// **'PDF or Excel ready'**
  String get notice9;

  /// No description provided for @notice10.
  ///
  /// In en, this message translates to:
  /// **'Import finished'**
  String get notice10;

  /// No description provided for @notice11.
  ///
  /// In en, this message translates to:
  /// **'Month is over'**
  String get notice11;

  /// No description provided for @notice12.
  ///
  /// In en, this message translates to:
  /// **'Count your cash'**
  String get notice12;

  /// No description provided for @notice13.
  ///
  /// In en, this message translates to:
  /// **'Account went below zero'**
  String get notice13;

  /// No description provided for @backupWhere.
  ///
  /// In en, this message translates to:
  /// **'Where to back up'**
  String get backupWhere;

  /// No description provided for @backupDrive.
  ///
  /// In en, this message translates to:
  /// **'Google Drive'**
  String get backupDrive;

  /// No description provided for @backupPhone.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get backupPhone;

  /// No description provided for @backupBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get backupBoth;

  /// No description provided for @backupPhoneWarn.
  ///
  /// In en, this message translates to:
  /// **'If the phone is lost, this backup is lost too.'**
  String get backupPhoneWarn;

  /// No description provided for @phoneFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup in a folder on this phone'**
  String get phoneFolderTitle;

  /// No description provided for @phoneFolderHelp.
  ///
  /// In en, this message translates to:
  /// **'Every night a copy is saved in the folder you choose. The last 7 nights are kept.'**
  String get phoneFolderHelp;

  /// No description provided for @phoneFolderNone.
  ///
  /// In en, this message translates to:
  /// **'No folder chosen yet.'**
  String get phoneFolderNone;

  /// No description provided for @phoneFolderChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder'**
  String get phoneFolderChoose;

  /// No description provided for @phoneFolderChange.
  ///
  /// In en, this message translates to:
  /// **'Choose another folder'**
  String get phoneFolderChange;

  /// No description provided for @phoneFolderSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone.'**
  String get phoneFolderSaved;

  /// No description provided for @phoneFolderBackUp.
  ///
  /// In en, this message translates to:
  /// **'Back up now to this folder'**
  String get phoneFolderBackUp;

  /// No description provided for @phoneFolderRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from this folder'**
  String get phoneFolderRestore;

  /// No description provided for @phoneFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no backups in this folder yet.'**
  String get phoneFolderEmpty;

  /// No description provided for @phoneFolderProblem.
  ///
  /// In en, this message translates to:
  /// **'The folder did not accept the backup. Choose it again.'**
  String get phoneFolderProblem;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// No description provided for @aboutMadeBy.
  ///
  /// In en, this message translates to:
  /// **'Made by Syed Musid, for Abul Hassan.'**
  String get aboutMadeBy;

  /// No description provided for @aboutFree.
  ///
  /// In en, this message translates to:
  /// **'Free, with no ads and no sign-up.'**
  String get aboutFree;

  /// No description provided for @aboutData.
  ///
  /// In en, this message translates to:
  /// **'Your cash book stays on this phone and in your own backups.'**
  String get aboutData;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @voiceTyping.
  ///
  /// In en, this message translates to:
  /// **'Voice typing language'**
  String get voiceTyping;

  /// No description provided for @voiceEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get voiceEnglish;

  /// No description provided for @voiceUrdu.
  ///
  /// In en, this message translates to:
  /// **'Urdu (اردو)'**
  String get voiceUrdu;

  /// No description provided for @pinWait.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong tries. Wait {seconds, plural, =1{1 second} other{{seconds} seconds}}.'**
  String pinWait(int seconds);

  /// No description provided for @transferOtherToo.
  ///
  /// In en, this message translates to:
  /// **'For a transfer, its entry in the other account is deleted too.'**
  String get transferOtherToo;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @transactionNames.
  ///
  /// In en, this message translates to:
  /// **'Transaction names'**
  String get transactionNames;

  /// No description provided for @transactionNamesHelp.
  ///
  /// In en, this message translates to:
  /// **'These names are suggested while you type an entry.'**
  String get transactionNamesHelp;

  /// No description provided for @newName.
  ///
  /// In en, this message translates to:
  /// **'New name'**
  String get newName;

  /// No description provided for @renameName.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get renameName;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @nameTaken.
  ///
  /// In en, this message translates to:
  /// **'That name is already in this list'**
  String get nameTaken;

  /// No description provided for @deleteNameAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete the name {name}? It will not be suggested any more. Entries that use it stay as they are.'**
  String deleteNameAsk(String name);

  /// No description provided for @backupAndRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup and Restore'**
  String get backupAndRestore;

  /// No description provided for @accountSummary.
  ///
  /// In en, this message translates to:
  /// **'Account Summary'**
  String get accountSummary;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @groups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get groups;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get newGroup;

  /// No description provided for @editGroup.
  ///
  /// In en, this message translates to:
  /// **'Edit group'**
  String get editGroup;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get groupName;

  /// No description provided for @groupAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts in this group'**
  String get groupAccounts;

  /// No description provided for @inGroup.
  ///
  /// In en, this message translates to:
  /// **'in {group}'**
  String inGroup(String group);

  /// No description provided for @deleteGroupAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete the group {name}? Its accounts and entries stay as they are.'**
  String deleteGroupAsk(String name);

  /// No description provided for @noGroups.
  ///
  /// In en, this message translates to:
  /// **'No groups yet. Make one to see some accounts added together.'**
  String get noGroups;

  /// No description provided for @grandTotal.
  ///
  /// In en, this message translates to:
  /// **'Grand total'**
  String get grandTotal;

  /// No description provided for @moveGroup.
  ///
  /// In en, this message translates to:
  /// **'Hold and drag to move'**
  String get moveGroup;

  /// No description provided for @pinAccount.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pinAccount;

  /// No description provided for @unpinAccount.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpinAccount;

  /// No description provided for @accountColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get accountColor;

  /// No description provided for @accountIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get accountIcon;

  /// No description provided for @lookNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get lookNone;

  /// No description provided for @openOn.
  ///
  /// In en, this message translates to:
  /// **'Open the cash book on'**
  String get openOn;

  /// No description provided for @summaryHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap an account to open it.'**
  String get summaryHelp;

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @transferFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get transferFrom;

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get transferTo;

  /// No description provided for @transferAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get transferAmount;

  /// No description provided for @chooseAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose the other account first'**
  String get chooseAccount;

  /// No description provided for @needTwoAccounts.
  ///
  /// In en, this message translates to:
  /// **'A transfer needs two accounts. Add another one in Accounts.'**
  String get needTwoAccounts;

  /// No description provided for @transferToWords.
  ///
  /// In en, this message translates to:
  /// **'Transfer to {account}'**
  String transferToWords(String account);

  /// No description provided for @transferFromWords.
  ///
  /// In en, this message translates to:
  /// **'Transfer from {account}'**
  String transferFromWords(String account);

  /// No description provided for @transferSaved.
  ///
  /// In en, this message translates to:
  /// **'{amount} transferred'**
  String transferSaved(String amount);

  /// No description provided for @changeTransferAsk.
  ///
  /// In en, this message translates to:
  /// **'This changes the entries in both accounts. Save the changes?'**
  String get changeTransferAsk;

  /// No description provided for @deleteTransfer.
  ///
  /// In en, this message translates to:
  /// **'Delete this transfer'**
  String get deleteTransfer;

  /// No description provided for @deleteTransferAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete this transfer of {amount}? The entries in both accounts go to Deleted Transactions for 30 days.'**
  String deleteTransferAsk(String amount);

  /// No description provided for @transferDeleted.
  ///
  /// In en, this message translates to:
  /// **'Transfer deleted'**
  String get transferDeleted;

  /// No description provided for @cashCalculator.
  ///
  /// In en, this message translates to:
  /// **'Cash Calculator'**
  String get cashCalculator;

  /// No description provided for @noteCount.
  ///
  /// In en, this message translates to:
  /// **'How many of ₹{value}'**
  String noteCount(int value);

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @clearCountsAsk.
  ///
  /// In en, this message translates to:
  /// **'Empty all the counts?'**
  String get clearCountsAsk;

  /// No description provided for @useAsIncome.
  ///
  /// In en, this message translates to:
  /// **'Use as Income'**
  String get useAsIncome;

  /// No description provided for @useAsExpense.
  ///
  /// In en, this message translates to:
  /// **'Use as Expense'**
  String get useAsExpense;

  /// No description provided for @deletedTransactions.
  ///
  /// In en, this message translates to:
  /// **'Deleted Transactions'**
  String get deletedTransactions;

  /// No description provided for @binHelp.
  ///
  /// In en, this message translates to:
  /// **'Deleted entries are erased after 30 days. They are not counted in any total.'**
  String get binHelp;

  /// No description provided for @binEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been deleted'**
  String get binEmpty;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @deleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get deleteForever;

  /// No description provided for @deleteForeverAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete {amount} forever? It cannot be brought back.'**
  String deleteForeverAsk(String amount);

  /// No description provided for @deleteTransferForeverAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete this transfer of {amount} forever? Both entries go, and cannot be brought back.'**
  String deleteTransferForeverAsk(String amount);

  /// No description provided for @emptyBin.
  ///
  /// In en, this message translates to:
  /// **'Empty bin'**
  String get emptyBin;

  /// No description provided for @emptyBinAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete everything here forever? It cannot be brought back.'**
  String get emptyBinAsk;

  /// No description provided for @entryRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get entryRestored;

  /// No description provided for @binAccount.
  ///
  /// In en, this message translates to:
  /// **'Account: {account}'**
  String binAccount(String account);
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ur'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppL10nEn();
    case 'ur':
      return AppL10nUr();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
