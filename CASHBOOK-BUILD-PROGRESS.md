# Abul Hasan's Cash Book: build progress

Spec: `CASHBOOK-APP-SPEC.md` (build plan in §7). App code: `cashbook_app/`. Nothing is committed to Git yet.

## Step 0: set-up (29 Nov 2026)

**Done**
- New Flutter project `cashbook_app/`, Android only, package id `com.abulhasan.cashbook` (separate from the shop app). Needs Android 8 or newer.
- App name "Cash Book" on the home screen, "Abul Hasan's Cash Book" inside. Icon made from the approved logo.
- Plain blue start-up screen, then the approved intro (about 1.8 s, tap to skip, still picture with "reduce motion").
- Lock: make a 4-digit PIN on first open; fingerprint with the PIN as backup; "Forgot PIN?" uses the fingerprint; locks again after 1 minute away. Only a scrambled (salted hash) form of the PIN is stored.
- English and Urdu (right-to-left, Noto Naskh). For now the app follows the phone's language.
- Local database with all the tables in spec §6, one account "Cashbook" and the sample categories.
- After unlocking: the blue bar with the account name and "No entries yet".
- Android's automatic cloud backup is switched off.
- Code graph built for `cashbook_app/` only (`cashbook_app/.code-review-graph/`).

**Tests:** 30 pass (`flutter test` in `cashbook_app/`). `flutter analyze` shows 2 "deprecated" notes in the auto-made translation file only.

**Checked on a virtual Android phone (release build):** first-open PIN, the cash book screen, PIN screen after a restart, Urdu, icon and name, full intro. Not checked there: fingerprint (tests use a pretend one).

**Problems met and fixed**
- One test hung: the test had no pretend phone to answer "close the app" on Back. The test now checks that Back leaves the app.
- The start of the intro played behind Android's start-up screen. It now waits until it can be seen (has a test).
- The intro slid up over black instead of the lock screen (has a test).

**On the Samsung (R5CY34L920Y), 29 Nov 2026:** installed (main phone space only, not Secure Folder) and opened; it is running with no crash in the phone's crash log. The user tried it there and said "All worked" (asked about the intro, PIN and fingerprint). Step 0 is done. App file: `cashbook_app/build/app/outputs/flutter-apk/app-release.apk`.

**Left / open**
- The family should check the Urdu words.
- "Lock again after" is fixed at 1 minute until Settings (step 5). The spec gives no starting value.
- The app is signed with the computer's test key. A proper release key (the user types its password) must be made **before he enters real data**: changing the key later means removing the app, which erases its data.

## Step 1: accounts (29 Nov 2026)

**Done**
- The account name with ▾ on the blue bar opens the Accounts list.
- Each row: name, balance (green above 0, red with "−" below, blue at 0), Rename and Delete. A tap on the row switches to it.
- **New account** asks for a name (up to 30 letters; an empty one cannot be saved). It is added at the end of the list; a tap switches to it.
- Delete asks first ("Delete Home and its 2 entries?", **Keep / Delete**). The only account's Delete is greyed out.
- The app opens on the last account used.
- English and Urdu words; white cards and the blue button.

**Tests:** 45 pass. `flutter analyze` still shows only the 2 "deprecated" notes in the auto-made translation file.

**Checked on a virtual Android phone (release build):** list, new account, delete question and Keep, switching, and the last account remembered after a restart; no crash. Not checked there: rename, confirming Delete, Urdu and dark mode on these new screens (tests cover rename, Delete and Urdu with large text).

**Samsung:** updated (installed over the old one) and opened; it is running with no crash in the phone's crash log. The user tried it there and said "All worked" (asked about adding, switching, renaming and deleting accounts). Step 1 is done.

**Left / open**
- There are no entries yet, so every balance on the phone is ₹0, and the totals under the list come with step 2 (balances with entries are checked by tests).
- Step 3: deleting an account must also remove its bill photo files.
- The 30-letter limit on names is not in the spec; tell the user.
- The family should check the new Urdu words.

## Step 2: main screen (30 Nov 2026)

**Done**
- Period chips (All, Daily, Weekly, Monthly, Yearly; opens on Monthly) and the blue period bar with ‹ ›. Weeks run Saturday to Friday. Daily shows "Today".
- Entry list: day rows and entry cards, newest first, amounts in the Income or Expense column. The column header stays while the list scrolls.
- Bottom: Income and Expense buttons (**faded and not working until step 3**) and Total Income, Total Expense, Balance.
- Search (as in the design, it searches the period on screen, and the totals follow what is shown). Old searches: 5 shown, 20 kept, ✕ removes one. A search is remembered on the keyboard's search key.
- The 📄 PDF and ⋮ buttons are not shown yet (steps 4 and 5).

**Tests:** 64 pass. Totals for all five periods match sums worked out by hand, with entries on the midnight edges of each period; the "All" balance equals the accounts list balance. `flutter analyze` shows only the 2 old notes.

**Problem met and fixed:** with very large text and the keyboard up on a small screen, the bottom part did not fit (has a test). It can now scroll when space is that tight.

**Checked on a virtual Android phone (release build, made-up entries in a temporary demo copy, since removed):** list, totals (match hand sums), header staying while scrolling, search with an old search, Urdu in dark mode; no crash.

**Samsung:** updated with the real app and opened; running, no crash in the phone's crash log. It has no entries, so it shows an empty list and ₹0. The user tried it and said "all worked" (asked about the period buttons, arrows and search). Step 2 is done.

**Left / open**
- Step 3: tap an entry to edit; remember the search when a result is opened.
- The family should check the new Urdu words.
- With the keyboard open, little of the result list shows until the search key is pressed (suggestion given to the user).

## Step 3: entry screen (30 Nov 2026)

**Done**
- Income and Expense buttons open the entry screen; a tap on an entry opens it to change it.
- Income | Expense switch; date with ‹ › and calendar (the date and calendar icon are one button); time on two lines (both start at now).
- Amount with a calculator (× ÷ before + −, brackets, exact, rounded to the paisa); Notes with the phone's voice typing (English India, or Urdu); Description / Category with that type's categories and this account's past descriptions.
- Add Items (lines, "Use the total", button shows "2 items"); Add Bills (camera; small pictures, tap to see large; delete asks first).
- Save and exit; Save and continue (clears the boxes, keeps type, date and time). On a changed entry both save and go back, as in the design.
- ⋮ › Delete this entry (asks first). Bill photo files are removed when their entry or account is deleted, and only after a successful save when a photo is taken off.
- Opening a search result now remembers the search.
- Bill photos are kept inside the app, shrunk to 1600 px; **step 6's backup must include the `bill_photos` folder**.
- New package: `image_picker` (camera). Voice typing uses Android's own screen; no microphone or camera permission.

**Tests:** 92 pass, no warnings. `flutter analyze` shows only the 2 old notes.

**Problems met and fixed**
- The "saved" message covered the Save buttons (and the Income/Expense buttons): the bottom bars now sit under the message (found by tests).
- Normal-size text pushed the time under the date; now side by side (has a test).
- The phone number keypad hid + and showed no ÷: the calculator now uses the full keyboard with a number row (+ − × ÷ are under ?123).
- If removing an old photo file had failed after a save, the new photos would have been deleted (found by reading the code).

**Checked on a virtual Android phone (release build, 360 dp wide for the entry screen):** save and continue, calculator sum, saved entry after restart, real camera photo kept after save, voice typing screen opens (English India; no words spoken), delete; no crash. Not checked there: Add Items, Urdu and dark mode on the entry screen (tests cover items and Urdu with large text), spoken words arriving in Notes.

**Samsung:** updated and opened; running, no crash in the phone's crash log. Waiting for the user to try it.

**Left / open**
- Back without saving drops what was typed, with no question (the spec asks for none).
- Typing the sum needs ?123 for + − × ÷ (suggestion given: operator buttons in the calculator).
- Bill photos come from the camera only, as in the design.
- The family should check the new Urdu words.

## Step 3, three additions (30 Nov 2026)
The user said "ok add these". **`CASHBOOK-APP-SPEC.md` does not list them yet** (this chat may not edit it); they replace the matching "Left / open" lines above.

**Done**
1. The calculator has **+ − × ÷** buttons (signs go where the cursor is) and uses the big number keypad again. Brackets can no longer be typed from that keypad.
2. **Add Bills** asks **Take a photo** or **From the phone's photos** (one picture at a time; Android's photo picker, no new permission).
3. Back (the phone's or the arrow) asks "Leave without saving?" with **Keep editing / Leave**, only when something would be lost: amount, notes, description, items or bills typed or changed; on a saved entry also type, date or time.

**Fixed too:** the category suggestions could lie over the Save buttons; they now open above the box (has a test).

**Tests:** 99 pass, no warnings.

**Checked on a virtual Android phone:** the sign buttons (120+80÷4 = ₹140), picking a picture from the phone's photos and it staying after save, the question on the arrow and on the phone's Back, Keep editing, suggestions above the box with the keyboard open; no crash.

**Samsung:** updated and opened; running, no crash in the phone's crash log. The user tried it and said "All worked" (asked about step 3 and the three additions). Step 3 is done.

## Step 4: export and import (30 Nov 2026)

**Done**
- **PDF** button on the top bar; **⋮** holds **Export to Excel** and **Import old entries** (Backup and Settings come in steps 5 and 6).
- Both exports ask **This period** or **Pick dates**, cover the account on screen (all its entries in those dates, not only search results), and open the phone's share sheet. Oldest first; ends with Total Income, Total Expense, Balance. Items and bill photos are not in the files.
- PDF: A4, made by Android itself (`PdfTable.kt`), so Urdu and ₹ come out right; right to left when the app is in Urdu.
- Excel columns: Date, Time, Description / Category, Notes, Income, Expense. This app's own Excel imports back exactly.
- Import: choose the account and an .xlsx or CSV file → match columns (guessed, changeable) → check (Ready / Need a look / Already here) → Import (all or nothing). Same day, income/expense, amount and words = already here (time not compared). Total lines are ignored. A line with no time gets 12:00 AM. Need-a-look lines are listed with the reason and left out (no "Fix" buttons: the cash book spec does not ask for them). Old .xls files get a "save as .xlsx or CSV" message.
- The spreadsheet reader and writer are **copied** from the shop app (no shared code between the apps) and adapted; fixed in the copy: a minus amount with paise would have been written wrong in Excel.
- New packages: `file_picker`, `share_plus`.

**Tests:** 124 pass, no warnings.

**Problem met and fixed:** an export error message waited behind "Making the file…" (found by tests).

**Checked on a virtual Android phone** with a made-up CSV (64 good lines, 1 broken, Urdu words): real file chooser, column guess, check, import; totals ₹5,02,035 / ₹16,140.55 / ₹4,85,894.45 match sums worked out separately; PDF made and shared (4 pages, English and Urdu looked at); Excel made, opened with another reader (openpyxl), sums match; no crash. Not checked there: Pick dates, opening the files in a real Excel app, importing an .xlsx made by another program. (PDF and Excel contents were copied out of a debug copy; the release build was used for import and the PDF share sheet.)

**Samsung:** updated with the release build and opened; running, no crash in the phone's crash log. The user tried it and said "All worked" (asked about PDF, Excel export and import).

**Not met yet:** the step's goal "his old Excel file imports correctly". No copy of his file has been tried.

## Step 5: Settings, dark mode, text sizes (30 Nov 2026)

**Changed by the user:** "start step 5 but skip urdu mode just he should be able to write urdu in entries". **`CASHBOOK-APP-SPEC.md` still says English + Urdu** (§1, §3.4, §7); this chat may not edit it.
- The app is **English only**, also on a phone set to Urdu; there is no language setting. The home-screen name is "Cash Book".
- He can **type Urdu** in notes, description, item lines, names, categories and search: a box (and his words in the lists) reads right to left when they start in Urdu, in Noto Naskh. PDF, Excel, import and search keep working with Urdu words.
- The earlier Urdu translations (`app_ur.arb`) are left in the code, not used and not kept up to date.
- Voice typing now always listens in **English (India)**.

**Done**
- ⋮ › **Settings**: Theme (Light / Dark / Same as phone); Text size (Small / Medium / Large / Extra large, the design's sizes, on top of the phone's own); Lock again after 1 / 5 / 15 minutes (starts at 1); Income and Expense category lists (add, rename, delete; no two the same). Deleting a category leaves entries as they are. All remembered. Backup joins Settings in step 6.

**Tests:** 134 pass, no warnings.

**Problems found on the virtual phone and fixed (have a test):** at extra-large text "Expense" broke into two pieces, some amounts shrank below the other text, and "Description / Category" was cut off. Now with large text each entry's amounts sit under its words, each total has its own line, and the period shows on two lines.

**Checked on a virtual Android phone:** dark mode (main, entry, calculator, Settings), extra-large text (app alone, and with the phone's text enlarged too: lock, main, entry, Settings), light theme chosen on a dark phone (categories, main, accounts, import first step); no crash. Not checked there: typing Urdu with a real keyboard (tests cover it), changing the lock time (tests), import columns/check and export sheet in dark mode.

**Samsung:** updated and opened; running, no crash in the phone's crash log. The user tried it and said "All worked" (asked about Urdu typing and the new Settings). Step 5 is done.

## Step 6: backup and restore (30 Nov 2026)

**Changed by the user:** "this only make it such that it backups into his own device or the drive he has looged in make the app offline". **The spec (§2) still describes Google Drive backup with a nightly copy**; this chat may not edit it. No Google sign-in or Google set-up is needed now.

**Done**
- The app is **offline**: the release app's only permissions are for the fingerprint (no INTERNET), checked on the built file and on the Samsung.
- Settings › **Backup**: **Back up now** opens Android's Save screen (phone storage, or Google Drive if he is signed in to it on the phone: the Drive app does the uploading). Shows the time of the last backup.
- **Restore**: choose a backup file, see its date and how many accounts and entries it has, **Cancel / Replace**. It replaces everything; if anything is wrong nothing changes.
- One .zip holds accounts, entries, items, bill photos and category lists. Old searches, PIN and Settings choices are not in it. **The file has no password**: anyone who has it can read it.
- New package: `archive`.

**Tests:** 144 pass, no warnings. They include restoring onto a second pretend phone with identical data and photos, and refusing damaged or foreign files with nothing changed.

**Problem met and fixed:** the progress bar kept moving while the Replace question waited (found by tests).

**Checked on a virtual Android phone:** 64 imported entries and one bill photo backed up to phone storage, app uninstalled and installed fresh, restored; entries, totals, Urdu and photo came back; a second backup of the restored app matched the first record for record, the photo byte for byte; no crash.

**Samsung:** updated and opened; running, no crash in the phone's crash log. The user then said: "everything correct but i want it as you had done in abul hassans diary" (asked about backup and restore, including Google Drive).

**Then built (the user said "Yes, build it"):** backup like Abul Hasan's Diary (`../AbulHassanKiDiary`, only read; its Drive code adapted).
- Settings › **Google Drive backup**: connect his Gmail (`drive.file`: the app sees only its own files), nightly about 2:00 (WorkManager, needs network, retries), **Back up now**, **Restore from Drive** (list, ask, replace), keeps the last 30 in the folder "Cash Book backups", Change account, failure notice, battery settings button.
- The night job sends a copy the app makes **when he leaves it** (only rewritten if something changed). It uploads every night, changed or not, like the diary, so 30 copies of all bill photos can use a lot of Drive space.
- Not copied from the diary: Android's own automatic backup (stays off).
- The phone-file backup stays as **Copy as a file** (Save a copy / Restore from a file).
- **The app is no longer offline:** it now has INTERNET and notification permissions (the night job's library also adds wake-lock, start-after-restart and foreground-service ones). The internet is used only for Drive.
- Android code in `android/app/src/main/kotlin/com/abulhasan/cashbook/backup/`; new libraries `play-services-auth`, `work-runtime-ktx`.

**Tests:** 161 app tests and 11 Android Drive tests (against a pretend Drive server) pass. Run the latter with `gradlew :app:testDebugUnitTest` in `cashbook_app/android`.

**Serious problem met and fixed:** the first release build **crashed on opening** (the build's code trimming removed part of the night job's library). Fixed in `proguard-rules.pro`; checked on the virtual phone. The Samsung never got the crashing build.

**Checked on a virtual phone (release build):** opens, Settings shows both backup parts, Connect opens Google's sign-in screen, closing it leaves it not connected; no crash. No Google account was signed in. **Samsung:** updated with the fixed build; running, no crash in the phone's crash log.

**Waiting on the user:** Google set-up (`cashbook_app/DRIVE-SETUP.md`). **Never tried yet:** real Google sign-in, upload, list, download, and a real night run.

**The user's first try (30 Nov 2026): connecting failed.** The Samsung's log shows Google answering `UNREGISTERED_ON_API_CONSOLE` ("This android application is not registered to use OAuth2.0"): Google has no Android client matching this package name and SHA-1 (or a new one is not working yet). Needed: client with package `com.abulhasan.cashbook` (one "s" in "hasan"; the diary's has two) and the SHA-1 in `DRIVE-SETUP.md`, which matches the build installed on the phone.

**Not done / not checked**
- **No automatic nightly backup** (spec §2 asks for one). Only Back up now. Needs the user's decision.
- Saving to and restoring from **Google Drive** was not tried (the virtual phone has no Google account).
- The step's goal names a second phone: done on a fresh install on the virtual phone, not on a second real phone.

**Letting any Google account connect (30 Nov 2026):** the user wants this. In the Google project the permission screen was only now being set up (the earlier note that the diary's project was ready was wrong). It is in Testing; **Publish app** is greyed out, pointing to the Branding page. Best guess (mostly from forum posts): home page and privacy policy links are needed. With the user's OK, drafted `cashbook_app/site/index.html` and `privacy.html`, with the contact email the user gave. **Published** after the user said "Yes, publish": public repo `SyedMsidsm/abul-hasan-cashbook-site` (only those two files; commit uses the GitHub no-reply address), GitHub Pages at https://syedmsidsm.github.io/abul-hasan-cashbook-site/ and `/privacy.html`; both answered 200. If the policy changes in `site/`, the public copy must be updated too (ask first). Next, the user enters the links in Google's Branding page. Before writing, checked the built app for Firebase, analytics, ads and crash-report libraries (none found); the only web calls in its own code are to Google Drive.

**1 Dec 2026:** after the Google steps (connect, then Back up now) the user said "now it works". Not yet confirmed: that Google's **Audience** page says **In production** (if it says Testing, the connection ends after about 7 days), the file in Drive, **Restore from Drive**, a second Google account, and a real night backup.

**Checked over USB (1 Dec 2026, about 1:07 am):** app running, nothing in the crash log; Android holds the nightly job (due about 2:00, waiting only for the time), which the app schedules only when Google is connected. A check was set to run after 2:00.

**Tested on the Samsung over USB, unlocked by the user (1 Dec 2026, 1:11–1:13 am, made-up data):** connected; **Back up now** said "Backed up to Google Drive" and set the last-backup time; **Restore from Drive** listed both backups (1:05 and 1:12); after deleting one entry (₹44), restoring the 1:12 backup (question said 1 account, 3 entries) brought it back with the same totals (₹705 / ₹664 / ₹41); no crash. Screen pictures deleted from the PC.

**Noticed:** the screen says only "Connected: Google account", not which one (Google gives no address with the `drive.file` permission alone). Suggested to the user; not changed.

**Connected address shown (the user said "ok", 1 Dec 2026):** the app asks Drive itself (`about.get`, allowed with `drive.file`, so **no new permission**; the privacy policy already covers showing it). Learned on connecting; for an account connected earlier, at the next successful backup. This also fixes **Change account**: without the address the old permission was not taken back. Tests: 161 app, 12 Android pass. Installed on the Samsung (running, no crash; night job still due about 2:00). The user then saw the address on the phone. **Not yet tried there:** Change account.

**Night check:** the phone was not connected when the check ran after 2:00 (1 Dec), so the first night backup is **not verified**. The Samsung also does not have the improvements below yet. Both wait for the phone to be connected.

**Phone reconnected, 2:16 am: the night job had NOT run by itself.** Android held it only for "connectivity", although the phone was online (mobile data): it marked the app blocked from the network in the background (`APP_BACKGROUND`). Battery limit for Cash Book had not been removed. After installing the new version and opening the app (2:17), the waiting job started within seconds and ended `SUCCESS` with no failure notice (so very likely uploaded; **the Drive file is not yet confirmed**). New version runs, no crash; next night job due about 2:00 on 2 Dec. **Open problem:** night backup in the background is unproven. To try: Cash Book battery "Unrestricted", leave the app closed overnight, check Drive. At 2:21 am the user said the setting was done, but Cash Book was **not** on Android's battery exception list (the list had 17 other user apps); its App info page was opened on the phone so the setting can be checked. At 2:21 the user selected it: Cash Book is now on the exception list, and with the app in the background Android's network block is gone (`effective=NONE`, before it was `APP_BACKGROUND`). The waiting job (due in about 23 h 55 m) still listed connectivity as unmet, so **only the overnight run can prove it**. Handover: his phone needs this battery setting too.

## Improvements asked for (1 Dec 2026)
The user: "commit the cash book to git also i like the improvements do that plus in deleting rows give the option of deleting multiple and all at once". The version before these was committed first (`88b6e6c`, on `main`, not pushed). **The spec does not list these.**

**Done**
- **Delete several or all entries:** press and hold an entry, or ⋮ › **Select entries**; tap to tick; **Select all / Select none** (everything on screen: for a whole account choose **All** first); **Delete** asks with the count. Only ticked entries on screen are ever deleted; changing period clears the ticks; ✕ or Back stops. Bill photo files go too. "Rows" was taken to mean entry rows (not items, categories or accounts).
- **Night backup is skipped when nothing changed** since the last upload, unless Drive has no backup left. Back up now always uploads.
- **Voice typing language** in Settings: English or Urdu (India).
- **Wrong PINs:** after every 5 in a row, a wait of 30 s, then 1 min, then 5 min (repeats). Kept over restarts; fingerprint still opens and clears it.
- **Recent apps:** blank once he has left the app (Android 13+). It still shows while he switches straight from the open app; hiding that too would also block screenshots. Older Android blocks both.
- **Search:** with the keyboard up, the bottom buttons and totals hide.

**Tests:** 179 app tests and 13 Android tests pass.

**Problem met and fixed:** the tick box squeezed the amounts (seen on the virtual phone; has a test).

**Checked on a virtual phone:** press and hold, Select all (64), the delete question, recent apps after going home (blank), the 5-wrong-PINs wait, search with the keyboard, Urdu (India) on Google's voice screen; no crash. Not checked there: confirming a many-delete (tests), spoken Urdu, the night skip (tests).

**Pages:** `site/` now says night backup happens when something changed. The user then said "Yes, update them": both public copies were updated (only the night backup wording and the date), and the live pages show the new text.

## New features added to the spec (1 Dec 2026)
The planning chat said the user approved them: steps **6.5** (☰ menu: bin, Transfer, Cash Calculator, Transaction names, Account Summary) and **6.6** (other apps' imports, daily reminder, backup choice, repeats, About). **Not started.**

What built parts must change for 6.5: every delete (one entry, several, a whole account) goes to the bin instead of erasing, with bill photos kept; every total, list, search, export, suggestion and import check must leave the bin out; the database needs an upgrade that keeps existing data (new columns and tables, plus a way to keep a deleted account so it can come back); the backup format changes and must still read old backups; the top bar gets ☰.

**The updated spec is behind the user's choices in this chat:** it still says English and Urdu (the user chose English only, Urdu typing in entries) and "no sign-in" (the user chose diary-style Google sign-in); it also does not list multi-delete or the other 1 Dec improvements. These choices stand unless the user says otherwise.

## Step 6.5: ☰ menu (1 Dec 2026)
**Done** (spec §3.7)
- **☰ menu:** Accounts, Account Summary, Transfer, Transaction names, Cash Calculator, Deleted Transactions, Backup and Restore, Settings. ⋮ keeps Export to Excel, Select entries, Import old entries. Repeat entries and About come in 6.6.
- **Deleted Transactions:** every delete (one, several, a whole account) now goes here instead of erasing. Restore, Delete forever, Empty bin; erased after 30 days (checked when the app starts and when this screen opens). Never counted anywhere. Bill photos stay until erased for good.
- **Transfer:** an expense in From and an income in To, linked: change or delete one and both follow (asks first).
- **Cash Calculator:** ₹500 down to ₹1, remembered until Clear, Use as Income / Expense.
- **Transaction names:** replaces the two category screens in Settings.
- **Account Summary:** each account for the chosen period, tap to open it, PDF, no grand total.
- **Updating keeps data:** the saved data moves to version 2 by itself. Backups now hold the bin, transfers and cash counts; older backups still restore.

**Choices approved before building:** Settings and Backup moved into ☰; names kept from past entries (so a deleted name does not come back from an old entry); a deleted account stays hidden while its entries are in the bin, so restoring one brings it back; bin entries do not count as "already here" on import; cash counts are in backups.

**My own choices (the spec is silent; tell the user):** deleting an account does **not** delete the other half of its transfers (the other account keeps it as an ordinary entry); suggestions now come from one saved list for all accounts, not from each account's past entries; a renamed account does not change old "Transfer to ..." words until that transfer is saved again.

**Tests:** 209 app tests and the 13 Android tests pass. `flutter analyze`: only the 2 old notes in the made translation file.

**Problems met and fixed** (each has a test): very large text pushed Account Summary and the Cash Calculator total off the side; on the virtual phone the account name in Transfer's From box was cut in half, and "Clear" was hard to read on the blue bar.

**Checked on a virtual phone:** installed the previous version, made an entry and a second account, installed the new one over it (all kept, the old name "Milk" in Transaction names); a transfer; Account Summary and its PDF; Cash Calculator remembers after a restart; delete a transfer, both in the bin, Restore brings both back; Backup and Restore screen; no crash. Not checked there: Use as Income/Expense, Delete forever, Empty bin, editing a transfer, restoring a backup (tests only), real Google Drive with the new backup.

**Not installed on the Samsung:** waiting until the user has checked the overnight Drive backup (about 2:00 am, 2 Dec).

**Night backup, 1 Dec 3:18 am (phone's clock):** the user says the new backup is in Drive. This is before the 2 Dec run, so it does **not** yet prove a backup with the app left closed. It is probably the 2:17 am upload made when the app was opened (not checked in Drive by the assistant). The next night job is still waiting, due in about 23 hours. 6.5 is still not on the Samsung.

**6.5 installed on the Samsung, 1 Dec 3:19 am**, over the old version, because the user chose "Install now". Install succeeded; the night job is still waiting (due in about 23 hours) and the battery exception is still set. The assistant did not open the app, so **6.5 on the real phone is not checked yet**. This replaces the "not on the Samsung" lines above. For the night test: open it, try it, then leave it closed until Drive is checked after 2 am on 2 Dec.

**6.5 checked on the Samsung, 1 Dec 11:38 am** (looking only, at the user's request): old entries kept, totals agree (705 − 664 = 41), all 8 ☰ places listed. Opened Transfer (one account, so it says it needs two), Account Summary, Transaction names, Cash Calculator, Deleted Transactions, Backup and Restore (connected; last backup 1 Dec 2:17 am). No Cash Book crash in the phone's crash log since the install. Not tried on the phone: saving, deleting, restoring, PDF, back up now. Seen: white status bar text is hard to read over the light ☰ menu.

## Sending updates: Firebase App Distribution (1 Dec 2026)
The user chose "Free option 1" (new feature, not in the spec; the spec should be updated by its chat).

**Done:** Google's App Distribution add-on (beta, 16.0.0-beta21) with a check once each time the app starts (`UpdateCheck.kt`); it does nothing until `android/app/google-services.json` exists. Release signing reads `android/key.properties` if present, else the PC debug key (with a warning). `make-key.ps1` makes the permanent key; the user types the password. Backup screen text now says the internet is also used to look for new versions. Steps are in `cashbook_app/UPDATES-SETUP.md`. Git ignores the key files and `google-services.json`.

**Test fix:** the longer backup text moved Restore under the temporary "Backup saved" message, so one restore test missed the button. The test now waits for the message to leave. Not a fault in restore.

**Checked:** 209 app tests and 13 Android tests pass; analyze shows only the 2 old notices. Key script tried with throwaway passwords (bad ones refused, no overwrite). A build with a throwaway key and a fake Firebase file was signed with that key, showed Google's "Enable testing features" box over the PIN screen on the virtual phone, and "Not now" returned to the app without a crash. The normal build (no Firebase file) showed no box and did not crash. Throwaway files removed.

**New permissions from the add-on:** install apps (to install updates), and read/write storage (declared by Google's add-on).

**Not checked:** real Firebase, tester sign-in, a real update arriving, the box together with the PIN/fingerprint lock, Drive sign-in with the new key. Nothing installed on the Samsung. Nothing committed.

**Permanent key made by the user, 1 Dec.** SHA-1 (not secret) `9D:46:5B:21:76:79:DB:FB:99:BF:27:03:7E:FD:69:82:D2:36:3D:D8`. A release build signed with it matches (checked with apksigner; the assistant did not open `key.properties`). Release builds on this PC now use this key, so they cannot be installed over the test version on the Samsung without backing up and removing it first.

## Calendar (1 Dec 2026)
Asked for by the user for the brother, with screenshots of another app (an empty month). Proposed as 8 points and approved. New feature, not in the spec (the spec's chat should add it).

**Done:** ☰ → Calendar (below Account Summary); month bar with arrows; weeks start Sunday; each day's income (green) and expense (red), blank if none; transfers count as on the main screen; a tap on a day opens it in Daily view on the main screen; month's Total Income, Total Expense and Balance at the bottom; ⋮ → Accounts changes the account shown; no advert. My own choices: the account's name shows under the title; changing it in the Calendar changes the main screen only if a day is tapped; with very large text the totals scroll with the page.

**Checked:** 212 app tests pass (3 new); analyze shows only the 2 old notices. On the virtual phone, with two test entries, large amounts fitted, tapping the day opened it, no crash. Not checked on the virtual phone: arrows and ⋮ Accounts (tests only). Not on the Samsung.

## Firebase set-up (1 Dec 2026)
Done by the assistant in the built-in browser, signed in by the user, after the user's OK (adding Firebase cannot be undone): new Android client checked (package and SHA-1 right); Firebase added to `abulhassandiary`, Spark plan, Analytics off; Android app `com.abulhasan.cashbook` registered ("Cash Book", no SHA-1 entered there); App Distribution started (contact email shown to testers: the user's). Nothing uploaded, nobody invited. **Do not delete the Firebase project: that deletes the whole Google Cloud project.**

**Left:** (1) Enable the Firebase App Testers API: stopped because it means agreeing to the Google APIs Terms of Service, not yet approved. (2) `google-services.json`: the built-in browser did not save the download; the user downloads it into `cashbook_app/android/app/`.

**Firebase set-up finished, 1 Dec 1:23 pm.** The user approved the Google APIs terms; the Testers API page already showed "API Enabled", so nothing was clicked. `google-services.json` (from the user's Downloads; project `abulhassandiary`, this package) copied into `android/app/` (ignored by Git). Release build with it is signed with the permanent key; on the virtual phone Firebase started, the "Enable testing features" box showed, no crash. Not tried: tester sign-in, upload, a real update, Drive sign-in with the new key. This replaces the two "Left" items above.

**Backups checked before the key move, 1 Dec 1:27 pm.** The saved copy (`Download/Cash Book backup 2026-12-01 1326.zip`) opens: 1 account, 3 entries, income 705, expense 664, balance 41, which matches the main screen seen at 11:38. A second copy is on the PC (session scratch folder, temporary). Drive still shows last backup 2:17 am (Back up now has not succeeded since); no entry has changed since 30 Nov 00:40.

**Moved the Samsung to the permanent key, 1 Dec 1:34 pm**, with the user's OK to erase the old app. Backup file in Downloads matched the checked copy first. Old app removed; new build (Calendar, update check) installed and its signature checked on the phone. Waiting for the user: PIN, restore from the file, connect Drive, battery Unrestricted. Until Drive is connected again there is no night backup.

**After the move, 1 Dec 1:37 pm:** the user restored the file and says all is back and works. Checked on the phone: Drive connected with the permanent key, last backup 1:37 pm (so Drive sign-in works with the new key), night job waiting (due about 2:00 am), no crash. **Battery exception is not set** since the reinstall; the user has been asked to set it. The temporary PC copy of the backup was deleted. Restore from Drive not tried.

**Version 1.0.0+2 built, 1 Dec 1:44 pm** (only the number changed) for the update test. Checked: version code 2, permanent key, Firebase settings inside, 212 tests pass. The Samsung has version code 1, and its battery exception is now set. Not uploaded yet.

**Bug: installing an update crashed (1 Dec 2:12 pm, found by the user).** The app offered version 2, crashed on install and offered it again; the Samsung stayed on version 1 with its data. Phone log: "You need to use a Theme.AppCompat theme" — the add-on's Install screen takes the app-wide theme and the app had none. The earlier virtual-phone check stopped at the first box, so it missed this. **Fix:** AppCompat theme on `<application>`; test in `android_manifest_test.dart`. Reproduced on the virtual phone (Install screen opened by a temporary exported entry, not kept), crash gone with the fix. 213 tests pass. Built 1.0.0+3 (permanent key; Install screen not exported). **Release 2 in App Distribution has the bug: never invite anyone to it.** Versions 1 and 2 cannot update themselves, so 3 must go on by cable.

**1.0.0+3 installed on the Samsung by cable, 1 Dec 3:18 pm**, over version 1 with the user's OK. Version code 3; first-install time unchanged (not reinstalled); night job still waiting (about 2:00 am); battery exception still set. Not opened by the assistant: the user is to check the entries.

**3 on the Samsung checked by the user:** all works, no pop-up (expected, nothing newer). **1.0.0+4 built** (only the number changed) for the second update try. Not uploaded yet.

**In-app update 3 → 4 works on the Samsung, 1 Dec 3:53 pm.** The user says it updated and opens with the entries. Checked on the phone: version code 4, installed by Android's installer (not the cable), not reinstalled, no crash since 3:18 pm, the next check said "New release is older or is currently installed" (no repeat), night job waiting, battery exception set. The update crash is fixed. Seen in the same log: Firebase reports this package as "NOT_REGISTERED" for Android developer verification (matters for the 2027 rule; not checked further).

**Faulty release 2 deleted from App Distribution, 1 Dec**, with the user's OK. The page now shows one release, 1.0.0 (4). Only the user is a tester of it.

## Logo drafts (1 Dec 2026), waiting for the user's choice
Asked for with the logo-design skill: a less generic logo and a new animation, variations first, used only if accepted. **Nothing in the app has changed.** Drafts in `cashbook_app/logo-concepts/` (`build.py` makes them): A "Standing A" (recommended), B "Bahi", C "Ribbon Rupee"; each with three animations (1 opens up, 2 drops into place, 3 drawn by hand) in `logo-animations.html`; overview `logo-options.png`. Checked: rendered colour and one-colour; animation frames at the start, middle and end in headless Chrome; skill's file audit (A 100, B 91 with a white knock-out and one stroke to tidy if chosen, C 98). No trademark search. Not shown on a phone.

**Google sign-in audience checked:** In production, External.

**User's pick so far:** logo B with animation B3, and the brother's name animated first (the user writes it "Abul Hassan"; the app and spec say "Hasan": to be confirmed). Preview `logo-concepts/name-intro.html`: N1 letter by letter, N2 written with a gold line, N3 word by word; about 3 s (the current intro is 1.8 s). Frames checked at 0.6, 1.9 and 3.5 s in headless Chrome. **Not in the app yet.**

## Blue opening, widgets and notifications: drawings only (1 Dec 2026)
**User:** N2's gold line with N1's letters, on the app's blue (logo B, drawn as B3). `logo-concepts/name-intro.html` now shows only that, plus the blue icon (`b-blue-icon.svg`). Checked at 0.56, 1.9 and 3.5 s. Spelling Hassan/Hasan still to be confirmed.

Asked for notification and widget designs with the ui-ux-pro-max skill: `design-drafts/widgets-notifications.html` (`build.py` makes it): 28 widgets (W1–W28) and 13 notifications (N1–N13). The skill's automatic style (frosted glass, dark, new fonts) did not fit and was not used; its touch-size, contrast and "not colour alone" rules were. My suggestions, to be agreed: widget amounts hidden unless turned on; no amounts in notifications; only N1, N2, N4, N5 and N7 on. Only N1 exists in the app. N4 is in the spec (6.6); W25, W26, N5, N6 need Repeat entries (also 6.6). Everything else is **not in the spec**. N7 (update notification in the background) is not proven possible. Checked in headless Chrome at 940 and 500 px, light/dark and amounts hidden/shown: nothing cut off, no sideways scroll, no amount visible when hidden. Not checked at a real phone width or on a phone. Fixed while checking: hidden amounts still showing in rows, note counts giving the total away, two stacked buttons, a literal "{sign}".

**No app code changed.**

## Version 1.0.0+5: new logo, new opening, "Hassan" (1 Dec 2026)
**Approved by the user** ("Yes, Hassan") after the previews. The spec still says "Hasan", the old logo and a 1.8 s intro: the spec's chat should update it.

**Done:** icon = the bahi on the app's blue (`ic_book.xml`); one-colour layer for themed icons (`ic_book_mono.xml`); opening about 3 s: his name letter by letter over a gold line, then the logo drawn, then "Cash Book" (tap skips; reduce motion shows the still picture); app name "Abul Hassan's Cash Book". Package id, Drive folder, backups and the Urdu name unchanged.

**Bugs found while checking, fixed:** (1) the intro began behind Android's start-up screen, so his name appeared all at once: it now waits to hear from Android that the screen has gone (`start_screen.dart`, MainActivity), at most 2 s (tests in `start_screen_test.dart`); (2) a name wider than the screen overflowed: it now shrinks to fit (found by the tests); (3) on a themed-icon phone, Android's own one-colour icon read as a "K" (checked by eye).

**Checked:** 217 app tests and the Android tests pass; analyze: the 2 old notices. On the virtual phone, recorded frames showed the letters arriving over the line (a temporary build without the Firebase file, so that Google's first-install box did not cover them; its logo-drawing frames were seen in the earlier recording). The real build: version code 5, permanent key, Firebase settings inside, starts without a crash, icon right in colour and themed. The temporary builds were deleted.

**Not checked:** on the Samsung. The notification icon is still the old two-page shape (not in any preview). On a first install, Google's "Enable testing features" box covers the opening. The public privacy pages and the Google permission screen name were not changed.

**Version 5 uploaded by the assistant, 1 Dec**, on the user's permission, with the `firebase` tool as syedmusidsm@gmail.com (added by the user with `firebase login:add`; the PC's default login is another account and was left alone). Distributed to that one tester only; notes "New logo and opening". The user asked for this to be done for them each time they give permission. The Samsung was not connected, so the update on it is not checked.

**The user updated the Samsung to version 5 themself, 1 Dec.** Checked by the assistant afterwards: version code 5; see the next line for the install time, crash log and night job. The look of the icon and opening on the phone is for the user to confirm.

## Widgets and notifications: "Build all" (1 Dec 2026)
The user chose all the drawings. **Not in the spec** (except the daily reminder N4 and Repeat entries, step 6.6): the spec's chat should add them. Groups, one at a time: 1 = W1-W7; 2 = W8-W14; 3 = W15-W24, W27, W28; 4 = notifications N2-N4, N7-N13 (N7 is a trial); 5 = Repeat entries, then W25, W26, N5, N6. N1 already exists. The Urdu voice option stays unless the user asks to remove it.

### Group 1: W1-W7 (version 1.0.0+6)
**Done:** seven home screen widgets (two add buttons; add bar with search; round add button, which opens on Income; month balance; month totals with buttons; today in/out; today's newest 3 entries with buttons), for the account used last. Settings: "Amounts on home screen widgets" Hide (default) / Show; hidden amounts are not even sent to Android; names always show. The app works out and formats the figures (`widget_data.dart`); Android only picks by date. Redrawn when the app is left and at its start; Android redraws every half hour, so a new day can show up to about 30 minutes late. A tap opens the app and acts only after the intro and the PIN; a new entry opens on top of whatever is open (nothing half-typed is lost); Search acts only from the cash book itself.

**My choices where the drawings were silent:** W3 opens on Income; a tap elsewhere on a widget just opens the app.

**Checked:** 227 app tests (10 new) and 19 Android tests (6 new) pass; analyze: the 2 old notices. On the virtual phone: all seven registered, previews seen for all; month totals and today's entries placed on the home screen; hidden at first; after Show, figures matched the main screen; a button tap asked for the PIN and then opened Expense with the keyboard; with the app not running, a tap went through the PIN to Income; one app screen alive; no crash.

**Not checked:** on the Samsung (its launcher sizes may differ); the other five widgets placed on a home screen; search from a widget on a phone (tests only); dark mode widgets; the half-hour redraw and a real day change on a phone (tests only).

**Version 6 uploaded, 1 Dec**, with the user's permission, to the user only. The first two tries did not finish (the second ended after 4 minutes with "Failed to upload release"); the third succeeded after about 7 minutes. On the Samsung (still version 5) the assistant opened Cash Book; the phone's log shows the update check found build 6. It is waiting at the fingerprint prompt, which only the user can answer.

**Samsung on version 6, 1 Dec 7:08 pm** (the user took the update). Checked: installed by Android's installer over the old one, no Cash Book crash since 6:58 pm, battery exception set, night job waiting (about 2:00 am), the phone lists all 7 widgets. Widgets on the user's home screen are not checked yet.

### Group 2: W8-W14 (version 1.0.0+7, 1 Dec 2026)
The user said "Yes, build group 2" (taken as: group 1 looks and works right on the Samsung).

**Done:** one account (W8, with a "Which account?" list when it is placed; long-press > reconfigure changes it), all accounts (4 rows, then "and N more"), Account Summary (3 rows, no grand total), Summary button, month calendar (weeks from Sunday, + and -, a tap on a day opens it), this week (Saturday to Friday), today's date with today's balance. Balances and month figures come from the app's own account and summary code; hidden amounts are not sent to Android. A deleted account's widget says "Account deleted" and can never add into another account. Sample pictures for the two list widgets in Android's widget list.

**My choices where the drawings were silent:** Add entry opens on Income and makes that account the one on show; Summary and calendar taps show this month.

**Bug found on the virtual phone, fixed with a test:** with the app left on Settings, a day tap changed the cash book underneath, so Settings stayed in front and nothing seemed to happen (an account tap and Search the same, including group 1's Search on version 6). A tap now closes what is over the cash book, stopping at an entry, a transfer or an import, which ask before closing. The new test failed before the fix.

**Checked:** 236 app tests and 23 Android tests pass; analyze: the 2 old notices. Version 7 file: permanent key, Firebase settings inside. On the virtual phone, with amounts shown: month calendar, this week, one account (chooser listed both accounts), all accounts and Account Summary placed; their figures matched the app; Add entry saved into the chosen account and the balance followed; a day tap and an account-row tap opened the right thing after the PIN; calendar rows not doubled after redraws; no crash and no widget error in the log.

**Not checked:** Summary button and today's date placed on a home screen; their taps and the calendar header's tap on a phone (the app side has tests); reconfigure; more than 3 or 4 accounts on a phone; dark mode; the Samsung.

**Version 7 uploaded, 1 Dec about 10:37 pm**, with the user's permission, to the user only (first try, 83 s). The assistant restarted Cash Book on the Samsung; the phone's log shows the update check found build 7 at 10:38 pm. The user then had another app in front, so the update was left to them.

**Samsung on version 7, 1 Dec 10:44 pm** (the user took the update). Checked: installed by Android's installer over the old one, no Cash Book crash and no widget error since 10:36 pm, battery exception set, night job waiting (about 2:00 am), the phone lists all 14 widgets. How the new widgets look and work on the Samsung is not checked yet.

### All the other widgets, W15-W28, with Repeat entries (version 1.0.0+8, 1 Dec 2026)
The user said "build all the rest widgets all together". W25 and W26 needed Repeat entries, so it was built too (spec 3.8, step 6.6; the rest of 6.6 is not built). Notifications N2-N13 are not widgets and are not built.

**Done, Repeat entries:** Repeat on a NEW entry (never, day, week, month on a chosen day; a short month uses its last day); due entries are added when the app is opened or comes back to the front, dated the day due, with a repeat mark; ☰ > Repeat entries to edit, pause/start again, delete (asks; made entries stay). Choosing Repeat on an old date, editing or restarting never fills in past days. A deleted account's repeats stop and are paused if it comes back. **Database version 3, backup format 3** (reads 1 and 2; version 7 and older cannot read a new backup).

**Differs from the spec / my choices:** "added by itself on the due day" happens only when the app is next opened (nothing runs in the background); a saved entry has no Repeat choice (change it in the list); a repeat's account cannot be changed; today's due one is added whatever its time.

**Done, widgets:** transfer button; last transfer; count cash; last cash count; search bar; quick names (3 most used of each kind, "Other" only if used); backup status and backup bar (Android reads the backup's own state; warns on a failure or 3 days unconfirmed; a night with nothing new counts as confirmed; the night job redraws them); bin button; erased soon; next repeat; repeats coming up; month PDF button; files bar. Buttons only open the app behind the PIN: nothing is sent, deleted or restored from a widget. Hidden amounts (and note counts) are not sent to Android. Month PDF and Excel ask "this month or picked dates".

**Checked:** 266 app tests (including repeats, and an upgrade from version 2 data, the Samsung's, with every row unchanged) and 34 Android tests pass; analyze: the 2 old notices. Version 8: permanent key, Firebase settings inside. On the virtual phone: the Repeat choice, the list and a transfer worked; all previews seen in Android's widget list; Backup bar placed on a home screen. The emulator's widget list then stopped accepting taps, so a temporary check build (not kept; its code removed) drew all 28 widgets from real data with Android's own RemoteViews: all drew, with right figures. Three odd list previews fixed afterwards.

**Not checked:** the new widgets placed on a home screen other than Backup bar; their taps on a phone (app side tested); a repeat falling due on a real later day; a backup with Drive connected and the backup widgets' good/warning states on a phone (tests only); dark mode widgets; the Samsung.

### Add widgets from Settings (after version 8, 2 Dec 2026)
The user asked for an option in the app to show the widgets and add them. **Done:** Settings > "Add widgets to the home screen" lists all 28 widgets (name and what it shows) each with an Add button; Add asks the phone to place it (Android's own confirm box), and if the phone's home screen cannot, a message says to press and hold the home screen > Widgets. No picture previews in the list (Android does not give them to the app).
**Checked:** 268 app tests (2 new) and the Android tests pass. Built as version 1.0.0+9 and uploaded to Firebase for the user only (2 Dec 2026). **Not checked:** on a real phone or the virtual phone; **Samsung (2 Dec 2026):** updated to 9 through the in-app update (installer packageinstaller, no new crashes); the user confirmed Add put a widget on the home screen.

### Notifications N2-N13 (version 1.0.0+10, 2 Dec 2026)
The user said "Build notifications". **Done:** Settings > Notifications has a switch for each of the 13 (on at first: N1 backup failed, N2 no backup for 3 days, N5 repeat added, N7 new version; the rest off), and an hour to pick for N4 (daily reminder, 7-10 PM, 9 PM at first) and N12 (count cash, 6-9 PM, 8 PM). Turning one on asks the phone's permission. None shows an amount; on the lock screen each says "Unlock to see this". A tap opens the app (behind the PIN) at the right place.
**How:** a check every 15 minutes (WorkManager) reads what the app saved for the widgets (the app now also saves the switches, the two hours, who is below zero and every repeat day; never an amount). N2 uses the backup's own state; N3 comes from the night backup; N5, N9, N10 are sent by the app (N9, N10 only if he has left the app). Once per day or per group each, so nothing repeats.
**My choices:** N6 and N8 and N11 come at 9 AM or later; N4/N12 are shown within 3 hours after their hour; no buttons inside a notification, only the tap. **N5** comes when the app is opened (repeats are only added then).
**Checked:** 271 app tests (3 new) and the Android tests (9 new for when each is due) pass; release build made. **Not checked:** any notification on a real phone; the 15-minute check on a phone; **N7 is a trial** (Google may not allow the background check); the virtual phone was not running. Uploaded to Firebase for the user only (2 Dec 2026); the Samsung is still on 9.

### Own time for the two reminders (version 1.0.0+11, 2 Dec 2026)
The user asked to set a personal time. The daily reminder (N4) and the cash count (N12) now use the phone's clock picker (any time, to the minute) in place of the fixed hours. The notice comes within 3 hours after the chosen time, never past midnight. **Checked:** 271 app tests pass; release build made. **Not checked:** on a phone; uploaded to Firebase for the user only (2 Dec 2026); the Samsung is on 10.

### Bug: notifications had no sound or vibration (version 1.0.0+12, 2 Dec 2026)
The user installed 11 and said the notifications work but make no sound or buzz. Cause: the notification channels were made with Android's default settings and no vibration, and a channel's settings cannot be changed after it is made. **Fix:** new channels ("reminders2", "backup2") that pop up (high importance), with the phone's notification sound and a buzz; the old silent ones are deleted. Only "Backed up" (N3) stays quiet on purpose. **Test:** none possible in the unit tests (Android classes); to be checked on the phone. Uploaded to Firebase for the user only (2 Dec 2026); sound and buzz still to be checked on the phone.

### Bug open: daily reminder did not come (version 1.0.0+13, 2 Dec 2026)
Version 12 was on the Samsung. The user set the Daily reminder to 4:58 PM with no entry written that day; the 15-minute check ran at 5:10 PM and nothing was shown. Cause **not found**. Version 13 only adds a log line to each check (switches, times, today's count, what is due; no amounts or names) so the cause can be read from the phone. Uploaded to Firebase for the user only. Next: install, wait for a check, read the log, fix with a test.

### Version 14 on the Samsung: notification shown (2 Dec 2026)
Version 14 (marks a reminder as sent only if really shown; logs why not) was uploaded to the user only and installed on the Samsung at 17:57 (no new crash). **Checked on the phone:** at 18:41 the check logged "n12 shown" for Count your cash (turned on by the user, time in the past); the phone's record shows it posted on channel reminders2 at high importance, with the phone's notification sound set on the channel. **Still open:** whether the user heard and felt it; the Daily reminder (N4) did not show earlier today and was already marked as sent by versions 12/13 (their log did not say why; cause of that first silence is not proven), so N4 is to be checked fresh tomorrow; lock screen look not checked. No code was changed in this session. **Sound (later, same day):** the user heard no sound for the 18:41 notice, but a plain test notification from the computer did make one. The phone's log shows it played the notice's sound (RingtonePlayer, notification_sound) and showed it as a pop-up at 18:41:24, the channel has sound and vibration on, the volume is at maximum and Do Not Disturb is off; so the app side looks right. Likely Samsung's Easy mute (mute with gestures) or the user was not near the phone; not proven. Idea for the user's OK: a "Send a test notification" button in Settings.

### Test notification button (version 1.0.0+15, 2 Dec 2026)
The user said yes to a "Send a test notification" button. **Done:** in Settings > Notifications; it asks the phone's permission if needed and shows a notification at once (same loud channel, sound and buzz), whatever the switches say. **Checked:** 272 app tests (1 new) and the Android tests pass; release build made. Uploaded to Firebase for the user only (2 Dec 2026; first try failed on the network, the second worked). **Samsung (2 Dec 2026, 19:16):** version 15 installed through the in-app update, no new crash; the user tapped the test button and heard and felt it (sound and buzz both work). **Not checked:** the lock screen look; the Daily reminder (N4) fresh tomorrow; the 'new version ready' notice (N7, a trial).

### Backup choice and About (version 1.0.0+16, 2 Dec 2026)
The user said "build those stuff" (spec 3.8: backup choice, About; import from other apps waits for sample files). **Done, backup choice:** Backup and Restore opens with "Where to back up": Google Drive (as before, the start), This phone, or Both. "This phone" and "Both" show a folder card: Choose a folder (the phone's own folder chooser; Android keeps the permission), last backup, Back up now to this folder, Restore from this folder (the same list screen as Drive, with the usual "Replace?" question). "This phone" alone warns: "If the phone is lost, this backup is lost too." The night job (around 2 am) now also saves a copy in the folder (kept: the last 7 nights; other files in the folder are never touched; skipped when nothing is new and a backup is still there) and tells him if the folder refuses it. Drive's own steps are unchanged; with "This phone" alone the night job needs no Google account. **Done, About** (last item in the menu): made by "Syed Musid, for Abul Hassan" (my wording; the user to correct), free with no ads, data stays on the phone and in his own backups, version number from the phone.
**Checked:** 278 app tests (6 new: choices, warning, folder card, choose and back up, when a night copy is needed, About) and Android tests (2 new: the 7-night tidy-up) pass; release build made. **Not checked on a phone:** the folder chooser, a write into a real folder or SD card, the night write, Restore from the folder. Uploaded to Firebase for the user only (2 Dec 2026); the Samsung was on 15. **Samsung (2 Dec 2026, 19:57):** version 16 installed through the in-app update, no new crash; the user says Choose a folder and Back up now worked. Not reported: the night save into the folder, Restore from the folder, Both, About.

### Hassan spelling, key copy, hand-over, brother invited (2 Dec 2026)
The user said Hassan is correct, and OK to the key copy, the hand-over and the invite; import from other apps is left for now.
- **Hassan:** the app already said Hassan. The two public pages (`site/` and the public copy in GitHub project `SyedMsidsm/abul-hasan-cashbook-site`, commit "Spell the name Hassan") now say Hassan, "Last changed" is 2 December 2026; the address did not change. `DRIVE-SETUP.md` says "Abul Hassan Apps". **Google's permission screen name** ("Abul Hasan Apps") is **changed on 2 Dec 2026** (Google Cloud > Auth Platform > Branding, project abulhassandiary): now "Abul Hassan Apps"; saved and still there after a reload; Google asked for no verification.
- **Key copy:** `cashbook.jks` copied to `C:\Users\Musid\Desktop\CashBook-KEY-BACKUP\` with a READ-ME. The key password lives in `android/key.properties` (not opened); the user must move the folder to a USB stick or their Drive and keep the password with it.
- **Hand-over:** `BROTHER-FIRST-INSTALL.md` (first-install steps in plain English).
- **Brother invited:** aebhb2012@gmail.com added as Firebase tester and sent version 1.0.0+16 (3 Dec; the first invite on 2 Dec went to a mistyped address, aebhh2012@gmail.com, which was then removed as tester). Drive backup may use any Google account.
- **Full test (version 16):** 278 app tests and the Android tests pass; analyze shows the 2 old notices. Not tried on a phone: night save to a folder, unattended Drive night backup, Restore from the folder, N7, N4 next day, lock-screen look, widgets other than the few tried.

### Big phone font broke the home screen (version 17, 3 Dec 2026)
The brother's video showed the two dates on two lines and "Date" above Income/Expense: a big font set on his phone switched on the "very large text" layout. Now the phone's own font size enlarges the app only up to 1.1 (`mostPhoneText`); for bigger text there is Settings > Text size. New test; 279 app tests pass, analyze shows the 2 old notices. Android tests not re-run (no Android code changed). **Sent to aebhb2012@gmail.com** on 3 Dec 2026 (the user said yes); not yet seen on a phone.

### Skip the logo animation (version 18, 6 Dec 2026)
The brother asked for it. Settings has a new choice "Logo animation when the app opens": Play it / Skip it (kept on the phone, key `skip_intro`; Play is the start). With Skip the app goes straight to the lock screen (or the cash book). New test; 280 app tests pass, analyze shows the 2 old notices. Release APK 1.0.0+18 built; **sent to aebhb2012@gmail.com on 6 Dec 2026** (user said yes), not seen on a phone. The saved choice is read a moment after the start, so on a phone the intro may show for a blink before it goes: not checked.

## Next
Version 15 is on the Samsung (widgets, Repeat entries, notifications, test button). The user chose to leave the open phone tests (lock screen, daily reminder next day, N7 trial, night backup) for now. Left before the brother: import from other cash-book apps (needs sample files), backup choice (Drive / phone / both), About page, step 7 full test and hand-over; save a safe copy of `cashbook.jks`; the Google permission screen and public pages still say "Hasan" (user's OK needed); trying the other widgets on a home screen; then invite the brother in Firebase. Nothing since 6.5 is committed.

### Moved to its own folder (6 Dec 2026)
Cash Book now lives in `Desktop\CashBook` with its own git history (no remote yet). Copied from the Ali Education repo; the original `cashbook_app/` and the two CASHBOOK files there are left as they were until the user says to remove them. `key.properties` and `google-services.json` were copied but are not in git. Checked here: analyze (the 2 old notices) and 280 tests pass. Not checked: a release build from this folder.

### Old folder deleted (6 Dec 2026)
A release build made here (1.0.0+18) has the same size, signer (SHA-256 starts f438343c) and Android code as the version 18 sent from the old folder; the Dart code file differs only in embedded paths. 280 app tests and 46 Android tests pass here. The old `AliEducation\cashbook_app` (4.9 GB of leftovers) and `design\cashbook` were then deleted. Not checked: this build on a phone.

### Old notes and choosing the account (version 19, 8 Dec 2026)
The brother asked for two things. **Notes:** while typing a note, notes written before that hold the typed letters are offered above the box (newest first, each once, up to 8, nothing before he types; deleted entries' notes are not offered). **Account:** a new entry has an Account box at the top (only when there is more than one account); it starts at the account on screen, Save and continue keeps the choice, and the message says "..., in Shop" when it went to another account. Changing an old entry has no account box (not asked). 290 tests pass (10 new, `test/entry_choices_test.dart`); analyze shows the 2 old notices. **Sent to syedmusidsm@gmail.com only** on 8 Dec 2026 (the user said send it to them first); not yet seen on a phone, the brother does not have it. Urdu words (کھاتہ, "{saved}، {account} میں") are mine.

### Account list like the video (version 20, 8 Dec 2026)
The user sent a video (a different cash book app) to show what the brother meant: an **Accounts** box under Description / Category; tapping it opens a list with a search box and Cancel. Done the same (`account_picker.dart`), replacing the drop-down. It also shows when **changing** an old entry (moves it to the other account; leaving after only that counts as a change); a transfer's halves have no box. 292 tests pass. **Sent to syedmusidsm@gmail.com only**, 8 Dec 2026; not seen on a phone.
**Version 20 also sent to the brother (aebhb2012@gmail.com), 8 Dec 2026**, on the user's yes.

### 2026-12-08: version 1.0.0+21 — Summary groups (sent to Syed only, for testing)
- Account Summary: the folder icon opens Groups (make, edit, delete, drag to reorder; an account is in one group only). Each group shows its own income, expense and balance and opens to its accounts; the Grand total shows once there is a group. The PDF follows the same layout.
- Database version 4 (new table `account_groups`, new column `accounts.group_id`); backups are format 4 and carry the groups, older backups still restore.
- Tests: 298 pass; analyze shows only the 2 old deprecation notices.
- Not done: groups are not kept open between visits to Summary. Urdu words need the owner's check. Not seen on a phone yet. Not sent to the brother, not committed.

- 2026-12-08, version 22 (sent to Syed only): groups stay open or closed between visits to Summary. 299 tests pass. Urdu words for groups confirmed correct by the user (the Urdu setting itself is gone; Urdu shows only if typed).

- Version 23 (Summary groups, new icon) also sent to the brother (aebhb2012@gmail.com), 8 Dec 2026, on the user's yes. Committed and pushed the same day.

### 2026-12-08: version 1.0.0+24 — pinned accounts, color and icon (sent to Syed only, for testing)
- Accounts: a pin icon on each row (no limit); pinned accounts go to the top of the list in the order pinned. The edit button now also picks a color (8) and an icon (8), or None.
- Main screen: a scrolling row of chips for the pinned accounts under the top bar, one tap switches; hidden when nothing is pinned. Color and icon show on the chips and in the Accounts list.
- Database version 5 (columns pin_order, color, icon on accounts); backup format 5 carries them, older backups still restore.
- Tests: 304 pass; analyze shows only the 2 old notices. Not seen on a phone, not sent to the brother, not committed. New Urdu words (پن کریں, پن ہٹائیں, رنگ, نشان, کوئی نہیں) not yet checked.

- Version 25 (sent to Syed only): the color and icon also show on the main top bar and on account cards in Summary. 305 tests pass. Not committed, not sent to the brother.

- Version 25 (pins, color, icon) also sent to the brother (aebhb2012@gmail.com), 8 Dec 2026, on the user's yes. Committed and pushed the same day.

### 2026-12-13: version 1.0.0+26 — day row follows the scroll, "Open the cash book on" (sent to Syed only)
- The day title of the day being read stays under the column headings; Settings chooses the opening period (Monthly by default).
- 309 tests pass. Not seen on a phone, not sent to the brother, not committed. New Urdu words need checking.
- Version 26 also sent to the brother, 13 Dec 2026; committed and pushed as 9089250.

### 2026-12-14: version 1.0.0+27 — date bar comes back on a small scroll up
- The period buttons and date bar move away while scrolling down and return on scroll up. 310 tests pass. Not committed, not sent to the brother.
- 2026-12-14: 1.0.0+27 sent to the brother (aebhb2012@gmail.com) on the user's yes. Committed and pushed the same day.

### 2026-12-21: version 1.0.0+28 — the date bar stays at the top
- The period buttons still scroll away and return on scroll up. 310 tests pass. Started on an emulator with no crash; not tried on a real phone.
- Sent to the brother (aebhb2012@gmail.com) on the user's request. Committed and pushed the same day.
