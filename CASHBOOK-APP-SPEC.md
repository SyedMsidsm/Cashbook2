# Abul Hasan's Cash Book — App Specification

A small **separate Android app** called **Abul Hasan's Cash Book**, for the owner: a cashbook for income and expense, laid out like the cash-book app he uses now, with **more than one account (book)**.

It is built from the Cashbook screens already designed for the shop app (spec S84, S87, S88). It shares **no code and no data** with the shop app. The clickable design for these screens is `design/ali-educational-app-preview.html` (☰ › Cashbook).

Status: **29 Nov 2026. The open questions are answered (§9); the logo and intro are approved (29 Nov 2026). Do not build until the user says so.**

---

## 1. Goals
- **Very easy to use**, and it looks like his current app, so there is nothing new to learn.
- Several accounts. Each account has its own entries and its own totals.
- Works with no internet; the data is his alone.
- English and Urdu (right-to-left, Noto Naskh), with English digits in both.
- All money is stored in whole paise, never as decimals. Every total on every screen must agree.
- Anything that can be added can be deleted, and every delete asks first.

## 2. Technology
- **Flutter**, Android only.
- Data lives **on the phone only**, in a local database (SQLite through `drift` or `sqflite`). There is no server, no sign-in and no Firebase.
- **Backup** runs once a night, plus **Back up now**. It goes to his own Google Drive, to a folder on the phone, or both (§3.8). **Restore** brings the data onto a new phone.
- Installed on his phone directly; the Play Store is not needed.

## 3. Screens

```
Main screen (one account)  ──tap Income / Expense / an entry──▶  Entry screen
     │
     ├─ title "Shop cash ▾" ──▶ Accounts list (switch, add, rename, delete)
     ├─ 🔍 search   📄 PDF   ⋮ (Excel export, Import, Backup, Settings)
```

### 3.1 Accounts (new)
- The account's name is in the **blue top bar with ▾**, for example "Shop cash ▾". Tapping it opens the **Accounts list**.
- **Accounts list:** one row per account, with its name and balance (green above 0, red below). Tap a row to switch to that account.
  - **+ New account** asks for a name (for example: Home, Shop cash, Savings, Brother).
  - **Rename** and **Delete** are on each row. Delete asks: "Delete *Home* and its 54 entries?" with **Keep / Delete**.
  - The last account cannot be deleted.
- The app opens on the **last account used**.
- An entry belongs to exactly one account. Search, totals, PDF and Excel all cover **the account on screen**.
- On first open there is one account, named "Cashbook", which he can rename.

### 3.2 Main screen (from S84 / S87)
- **Top bar** (blue `#2196F3`, white text): account name ▾, then 🔍 search entries (with old searches), 📄 PDF of the period shown, and ⋮.
- **Period chips:** All · Daily · Weekly · Monthly · Yearly. The chosen chip is outlined in blue. The app opens on **Monthly**.
- **Period bar** (blue) with ‹ › arrows, for example "01-Nov-2026 -> 30-Nov-2026".
  - Daily shows "Today" for today.
  - A week runs **Saturday to Friday**.
  - "All" has no arrows.
- **Column header:** Date · Income (green) · Expense (red). It stays at the top while the list scrolls. The date bar stays at the top too (21 Dec 2026). The period buttons above it scroll away with the list and come back on the first small scroll up.
- **Day rows** (grey), for example "Sat, 21 Nov 2026", newest first.
- **Entry rows** (white cards), newest first:
  - details ("Description - Notes") with the time under it;
  - the amount in the **Income** or the **Expense** column, with ₹ and Indian grouping (₹5,02,035).
  - Tap a row to edit it.
- **Bottom, always visible:**
  - big **Income** (green) and **Expense** (red) buttons;
  - under them, **Total Income · Total Expense · Balance** for the period. Balance is green above 0, red with "−" below 0, and blue at 0.

### 3.3 Entry screen (from S88)
- **Blue top bar:** ← and "Income" or "Expense". When editing, ⋮ holds **Delete this entry** (asks first).
- **White card:**
  1. **Income | Expense** switch.
  2. **Date** "‹ 23-Nov-2026 ›" with a calendar, and a **time** box with a clock. Both default to now.
  3. **Amount** box, labelled Income (green) or Expense (red), with a **calculator** (type 120+80−15, then **Use this amount**).
  4. **Notes**, with a microphone for voice typing.
  5. **Description / Category**, with suggestions from this account's categories and past descriptions.
  6. **Add Bills** (bill photos) and **Add Items** (item + amount lines; **Use the total**).
- **Bottom:** **Save and exit** (light blue) and **Save and continue** (blue; saves and clears the form for the next entry).
- The entry is saved into **the account on screen**.

### 3.4 Settings (⋮ › Settings)
- Language (English / اردو), text size, theme (Light / Dark / Same as phone).
- Backup: Google Drive status, **Back up now**, **Restore**.
- Category lists, separate for income and expense, editable. Sample expense categories: Home rent, Electricity, Groceries, Family, Medical, Other. Sample income categories: Salary, Rent received, Gift, Other.

### 3.6 Lock
- The app opens behind the **fingerprint**, with a **4-digit PIN** as backup. He sets the PIN the first time he opens the app.
- It locks again when it has been left for the chosen time: 1, 5 or 15 minutes (Settings).
- If he forgets the PIN, the phone's fingerprint unlocks the app and lets him set a new one.

### 3.5 Import and export
- **Export:** PDF or Excel of the account on screen, for the period shown or for picked dates.
- **Import** old entries from Excel or CSV into a chosen account. The steps are: match the columns, check (duplicates are skipped), then import.

### 3.7 ☰ Menu (added 1 Dec 2026, approved)
A ☰ button at the left of the top bar opens the menu, in this order:
**Accounts · Account Summary · Transfer · Repeat entries · Transaction names · Cash Calculator · Deleted Transactions · Backup and Restore · Settings · About**.

1. **Deleted Transactions (recycle bin).**
   - A deleted entry is not erased at once; it moves here.
   - Each row shows the account, the date, the details and the amount, with **Restore** and **Delete forever**. Delete forever asks first.
   - **Empty bin** asks first.
   - Entries in the bin are erased for good after 30 days.
   - Deleted entries never count in any total.
   - Deleting an account sends its entries here too, and restoring one of those entries brings the account back.
2. **Transfer:** moves money between two accounts in one step.
   - The screen asks for: From account, To account, amount, date and time, and notes.
   - It creates an **Expense** in the From account and an **Income** in the To account, each described as "Transfer to Home" or "Transfer from Shop cash".
   - The two entries stay linked: editing or deleting one changes or deletes both (it asks first).
   - From and To can't be the same account.
3. **Cash Calculator:** counts the cash in hand.
   - One row per note and coin: ₹500, 200, 100, 50, 20, 10, 5, 2, 1. Each row is count × value = row total, and the grand total shows at the bottom.
   - **Clear** empties every count.
   - **Use as Income / Use as Expense** opens the entry screen with that amount filled in.
   - The last counts are remembered until cleared.
4. **Transaction names:** the saved descriptions that appear as suggestions on the entry screen, as two lists (Income and Expense). Each name can be added, renamed or deleted. Renaming doesn't change old entries.
5. **Account Summary:**
   - One row per account showing its Total Income, Total Expense and Balance for a chosen period. The period uses the same chips and arrows as the main screen.
   - Tap a row to open that account.
   - There is **no grand-total row**, as decided in §9.
   - It can be exported as a PDF.

### 3.8 From the buyer-panel test (added 1 Dec 2026, approved)
1. **Import from other cash-book apps:**
   - Besides Excel/CSV, the Import screen reads the export files of common cash-book apps: the Excel/PDF reports of Khatabook and Cash Book apps like the one he uses now.
   - The steps are the same as Excel import: choose the app, choose the file, match the columns (guessed for known apps), check (duplicates are skipped), then import into a chosen account.
   - Before building, get real sample export files from these apps. A file that can't be read is shown as "Not supported, export it as Excel and import that instead".
2. **Daily reminder** (optional; off at first):
   - In Settings: **Daily reminder** on/off, and a time (default 9:00 PM).
   - The notification says "Did you write today's entries?". Tapping it opens the app on the last account used, behind the lock.
   - No reminder fires on a day that already has an entry.
3. **Backup choice** (Settings › Backup): **Google Drive**, **This phone**, or **Both**.
   - "This phone" saves the nightly backup file in a folder on the phone (or SD card) that he picks, keeping the last 7 days.
   - **Restore** works from either place.
   - If "This phone" alone is chosen, the screen warns: "If the phone is lost, this backup is lost too."
4. **Repeat entries:**
   - On the entry screen, a **Repeat** option: Never, Every day, Every week, or Every month on a chosen date.
   - On the due day the entry is added by itself to the same account, with a small "repeat" mark on its row.
   - A **Repeat entries** list in ☰ shows them all. Each can be edited, paused or deleted (delete asks first). Deleting a repeat doesn't delete entries it already made.
5. **About** (☰ › About):
   - Who made the app, and that it is free with no ads and no sign-up.
   - That the data stays on his phone and in his own backup only.
   - The version number.

## 4. Look
- His app's Material colours:
  - blue `#2196F3` for the bars;
  - Income button green `#43A047`, Expense button red `#EF5350`, with white text at 19 px bold;
  - green text `#1B5E20`, red text `#C62828`, Balance at 0 in blue `#1976D2`;
  - grey list `#EEEEEE` with white cards.
- Dark mode keeps the blue bars and the green and red buttons.
- Tap targets are at least 44 px. Text scales with the text-size setting; nothing is ever cut off.
- **App name:** Abul Hasan's Cash Book. On the phone's home screen, where space is short, it shows as "Cash Book".
- **Logo:** a plain white book on blue `#2196F3`, with a bookmark ribbon. On the open pages, one green line and one red line stand for income and expense. The design is in `design/cashbook/cashbook-logo-and-intro.html`.
- **Intro** (about 1.8 s, only on a cold start, tap to skip; with "reduce motion" on, it simply appears):
  1. On the blue background, the closed book rises into place.
  2. The cover swings open.
  3. The green line and then the red line draw across the pages.
  4. "Abul Hasan's" and "Cash Book" fade up under the book.
  5. The lock screen comes next (§3.6).
- The phone's own start-up screen is the same plain blue, so nothing jumps.

## 5. Calculations
- Balance (period) = Σ income − Σ expense in that period, for the account on screen.
- Account balance (shown on the Accounts list) = the balance on "All" for that account.
- All amounts are whole paise. Calculator results are rounded to the paisa.

## 6. Data (on the phone)
- `accounts`: id, name, sort order, created.
- `entries`: id, account id, type (in/out), amount in paise, date and time, description, notes, created and changed, **deleted at** (empty unless the entry is in the bin), **transfer id** (links the two halves of a transfer).
- `repeats`: id, account id, type, amount in paise, description, notes, how often (day/week/month + date), next due date, paused.
- `cash_count`: note or coin value, count. These are the last counts the Cash Calculator remembers.
- `entry_items`: entry id, item name, amount in paise.
- `entry_photos`: entry id, file path. Photos are compressed and included in the backup.
- `categories`: type (in/out), name, sort order.
- `search_history`: the box's text, last used. Kept on the phone only and not backed up.

## 7. Build plan (when the user says "build")
| # | Work | Done when |
|---|---|---|
| 0 | Project set-up, app name and icon, intro, lock, Urdu font, local database | The app opens on his phone behind the fingerprint |
| 1 | Accounts: list, switch, add, rename, delete | Switching accounts changes the list and the totals |
| 2 | Main screen: chips, period bar, list, totals, search | Totals match a hand calculation for every period |
| 3 | Entry screen: all boxes, calculator, items, photos, voice notes, edit, delete | Save and continue / Save and exit both work |
| 4 | Export PDF and Excel; import Excel and CSV | His old Excel file imports correctly |
| 5 | Settings, Urdu, dark mode, text sizes | Every screen works in English, Urdu, extra-large text and dark mode |
| 6 | Drive backup and restore | Restoring on a second phone gives identical data |
| 6.5 | ☰ Menu (§3.7): Deleted Transactions, Transfer, Cash Calculator, Transaction names, Account Summary | A deleted entry restores with its totals back; a transfer moves the same amount out of one account and into the other |
| 6.6 | Panel features (§3.8): import from other cash-book apps, daily reminder, backup to Drive / phone / both, repeat entries, About page | A repeat entry appears on its due day; the reminder skips a day that has entries; restore works from a phone backup |
| 7 | Full test on his phone, then hand-over | He signs off |

Tests are written alongside each step: unit tests for every total, a screen test for each screen, and the backup/restore test. Every bug fix gets its own test.

## 8. Not in this app
- Anything from the shop app: stock, billing, savings schemes, links to shop Receive/Pay.
- Sharing accounts between phones; online sync.
- A grand total across all accounts.
- Moving an entry from one account to another. (A **Transfer** creates two new linked entries instead, §3.7.)
- Savings schemes.
- One-tap WhatsApp sharing of reports (suggested by the panel, not wanted). A PDF export can still be shared from the phone's own share menu.

## 9. Answers (29 Nov 2026)
| # | Question | Answer |
|---|---|---|
| 1 | Name and icon | **Abul Hasan's Cash Book**, with a **plain** book logo (§4) |
| 2 | Grand total across accounts | **No** |
| 3 | Move an entry to another account | **No** |
| 4 | Lock | **Yes**: fingerprint with a PIN backup (§3.6) |
| 5 | Savings schemes | **No** |
| 6 | His old data | Not being brought over now, but **Import from Excel/CSV stays** in the app (§3.5) |
| 7 | The shop app's Cashbook | **Stays** in the shop app too. The two apps are separate and share nothing |
