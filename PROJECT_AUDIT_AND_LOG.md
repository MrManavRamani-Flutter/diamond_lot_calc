# Diamond Lot Calculator — Bug Audit, Feature Improvements & Change Log

**Last Updated:** `2026-12-14 17:16:00 +05:30`  
**Workspace:** `/Users/manavramani/Desktop/Projects/excel_app_cal`

---

## 1. Bugs Found & Fixed (Verified)

### Bug 1: `resetToBlank()` Left Stale Undoable History & Old `updatedAt` Timestamp — **FIXED**
- **Location:** `lib/state/app_state.dart` (lines 719–729)
- **Issue:** `resetToBlank()` replaced `activeSheet.categories` with `_buildBlankCategories()` (reusing `cat_minus2`, `cat_minus65`, `cat_plus65` and row IDs), without updating `activeSheet.updatedAt` or invalidating prior `history` entries.
- **Solution Applied:** Marked all existing `activeSheet.history` entries as `isUndone = true` and updated `activeSheet.updatedAt = DateTime.now()` on reset.

### Bug 2: `AnalyticsScreen` Progress Chart Ignored Deletions (`rowDelete`, `categoryDelete`) — **FIXED**
- **Location:** `lib/screens/analytics_screen.dart` (lines 91–122)
- **Issue:** `_buildBuckets()` only summed `entry`, `update`, `add`, and `remove`, ignoring `rowDelete` and `categoryDelete`.
- **Solution Applied:** Included `HistoryAction.rowDelete` and `HistoryAction.categoryDelete` in `relevantHistory` and subtracted `h.cts` / `h.amt` for non-undone deletions.

### Bug 3: `AnalyticsScreen` "Table-Wise Status" Ignored Lot 1 & Lot 2 — **FIXED**
- **Location:** `lib/screens/analytics_screen.dart` (lines 380–405)
- **Issue:** Status only compared Lot 3 (`+ Add`) vs Lot 4 (`- Remove`), showing orange "No Change" for tables that had active Lot 1 / Lot 2 stock.
- **Solution Applied:** Updated status labels to `+Add > -Rem`, `-Rem > +Add`, `Active` (when `totalCts > 0`), `Negative`, or `Empty`.

### Bug 4: Accessibility Large-Text Overflow Risk in `ActionLotCell` — **FIXED**
- **Location:** `lib/screens/spreadsheet_screen.dart` (lines 227–246)
- **Issue:** `extraBtnW` (`86.0` / `106.0 * _zoomScale`) was hardcoded without accounting for `MediaQuery.textScalerOf(context)`.
- **Solution Applied:** Measured `'Add'` and `'Remove'` button label widths with `_measureText(..., textScaler)` plus icon/padding width when computing `extraBtnW`.

### Bug 5: `HistoryScreen` Missing Filter for Row/Table Actions & Mixed `Update` Action — **FIXED**
- **Location:** `lib/models/lot_models.dart` (line 142), `lib/state/app_state.dart` (line 558), `lib/screens/history_screen.dart` (lines 145–175, 330–395)
- **Issue:** No filter chip existed for `rowAdd`, `rowDelete`, `categoryAdd`, `categoryDelete`, and `renameCategory` logged `HistoryAction.update`.
- **Solution Applied:** Added `HistoryAction.categoryRename` (badge `RENAME`), updated `renameCategory()` to use it, and added a **`Table / Row`** filter chip in `HistoryScreen`.

### Bug 6: `EditLotDialog` Rate Rounding Precision Loss on Re-Save — **FIXED**
- **Location:** `lib/widgets/edit_lot_dialog.dart` (lines 29–65, 81–90)
- **Issue:** Opening an accumulated Lot 3/4 cell whose weighted average rate had >2 decimals and tapping **Save** without changes recalculated `amt` using the 2-decimal rounded rate.
- **Solution Applied:** Tracked `_initialCtsText` and `_initialRsText`; if neither changed on Save, the dialog closes as a no-op, preserving exact `amt`.

---

## 2. New Features Implemented & Future Roadmap

### Implemented Today (`2026-12-14 16:56:11 +05:30`)
1. **Hide Empty Rows Toggle (`Hide Empty` chip)** — `lib/screens/spreadsheet_screen.dart`
   - Added a `FilterChip` in the Spreadsheet toolbar so users can hide all zero/empty rows and focus only on active entries.
2. **Instant 1-Tap Undo SnackBar (1.5s) + Recycle Bin (`BinScreen`)** — `lib/screens/spreadsheet_screen.dart`, `lib/screens/bin_screen.dart`, `lib/models/lot_models.dart`, `lib/state/app_state.dart`, `lib/app/home_shell.dart`
   - After any lot edit, `+ Add`, `- Remove`, row deletion, table deletion, or sheet deletion, an **UNDO** SnackBar appears for **1.5 seconds** (`Duration(milliseconds: 1500)`).
   - Once the 1.5s SnackBar disappears, deleted rows, size tables, and sheets remain safely in the **Recycle Bin** (persisted offline in `SharedPreferences`), showing their exact origin (`Sheet › Table`).
   - Restoring from the **Recycle Bin** (`restoreBinItem`) inserts the row, table, or sheet back into its **exact original sheet, table, and index** (even if you switched to another sheet), and removes it from the Bin.
   - If you tap **UNDO** within 1.5s (or Undo from History), the item is restored immediately and automatically removed from the Bin.

### Future Enhancement Ideas
| Area | Ideas |
| :--- | :--- |
| **Spreadsheet Grid** | Sticky table headers on scroll, Duplicate/Copy Row, `Save & Next` in `EditLotDialog`, Drag-to-reorder Size Categories |
| **Multi-Sheet** | Pin/Star sheets, Multi-sheet combined summary, Offline `.json` Backup & Restore |
| **PDF & Excel** | Multi-sheet PDF export (matching Excel multi-sheet export) |
| **Analytics** | Tap-to-inspect bar tooltips, Size `% Share` Donut/Pie chart |

---

## 3. Change & Solution Log (With Timestamps)

| Date & Time (`+05:30`) | Area / Files | Change / Finding | Solution / Status |
| :--- | :--- | :--- | :--- |
| `2026-12-14 10:09:56` | `lib/widgets/` | `_dependents.isEmpty` crash on dialog cancel | Moved `TextEditingController`s inside `StatefulWidget` dialogs (`d5ea177`) |
| `2026-12-14 10:27:01` | Multi-sheet, `AppState`, `SheetsHomeScreen` | Added Multi-Sheet Home Screen, offline INR (`₹`), `ERROR_CHECKLIST.md` | Implemented `SavedLotSheet`, sort/search, regression tests (`393693a`) |
| `2026-12-14 10:46:48` | `ExportSheetsDialog`, `SheetsHomeScreen`, `AnalyticsScreen` | Removed Excel import UI, added multi-sheet export selector & chart empty state | Added `ExportSheetsDialog` and empty-state card (`64584e5`) |
| `2026-12-14 10:59:50` | `AppState`, `ExcelService`, `SpreadsheetScreen` | Re-audit fixes: Undo safety, Excel `Sheet1` merge, PDF `0%`, 375px overflows | Standardized UI strings & fixed re-audit issues (`01b17a1`) |
| `2026-12-14 11:02:10` | `lib/main.dart`, `lib/app/` | Code organization | Extracted `HomeShell`, `ExcelLotApp`, `ExportSheetsDialog` (`31544fb`) |
| `2026-12-14 16:46:32` | Full Codebase Audit (`lib/`, `test/`) | Audited codebase and found 6 bugs + feature improvement opportunities | Created `PROJECT_AUDIT_AND_LOG.md` |
| `2026-12-14 16:56:11` | `lot_models.dart`, `app_state.dart`, `analytics_screen.dart`, `history_screen.dart`, `spreadsheet_screen.dart`, `edit_lot_dialog.dart`, `widget_test.dart` | Fixed all 6 bugs + added **Hide Empty Rows** toggle & **1-Tap Undo SnackBar** + regression tests | Verified with `flutter analyze` (0 issues) and `flutter test` (4/4 passed) |
| `2026-12-14 17:02:00` | `lot_models.dart`, `app_state.dart`, `bin_screen.dart`, `home_shell.dart`, `spreadsheet_screen.dart`, `widget_test.dart` | Set Undo SnackBar duration to **1.5s**, built persistent **Recycle Bin** (`BinItem`, `BinScreen`) with exact-location restore (`sheetId` → `categoryId` → `originalIndex`) & Undo/Bin sync | Verified with `flutter analyze` (0 issues) and `flutter test` (4/4 passed) |
| `2026-12-14 17:10:00` | `lot_models.dart`, `app_state.dart`, `excel_service.dart`, `pdf_preview_screen.dart`, `export_sheets_dialog.dart`, `settings_screen.dart`, `home_shell.dart`, `sheets_home_screen.dart`, `spreadsheet_screen.dart`, `edit_lot_dialog.dart`, `analytics_screen.dart`, `widget_test.dart` | **Fixed 4 remaining issues:** Bin auto-cleanup (30d / 100 max), `Cmd/Ctrl+Z` deleted sheet restore, Analytics live-total fallback on cleared history, Multi-sheet PDF export.<br>**Added 7 new features:** Offline `.json` Backup/Restore, Pin/Star Sheets, Combined Multi-Sheet Summary, Sticky Table Headers, `Save & Next` in `EditLotDialog`, Duplicate Row & Reorder Size Tables, Interactive Bar Tooltips & Size `% Share` Donut Chart | Verified with `flutter analyze` (0 issues) and `flutter test` (4/4 passed) |
| `2026-12-14 17:16:00` | `spreadsheet_screen.dart`, `analytics_screen.dart`, `sheets_home_screen.dart`, `app_state.dart` | **Fixed 5 edge cases:** Jump chip target moved to body `SliverToBoxAdapter`, `Save & Next` skips hidden empty rows when `Hide Empty` is ON, Donut `% Share` uses `positiveTotalCts` denominator, Added **Copy & Share** to Combined Summary dialog, Bin sheet restore replaces auto-created blank `'Main Sheet'` | Verified with `flutter analyze` (0 issues) and `flutter test` (4/4 passed) |
