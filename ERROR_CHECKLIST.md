# Diamond Lot Calculator — Error Prevention & Regression Checklist

Use this checklist before every release or every ~10 updates (and run `flutter analyze && flutter test` to verify automatically).

## 1. Dialogs, Focus & Keyboard Lifecycle
- **NEVER dispose `TextEditingController` or `FocusNode` right after `await showDialog(...)`:** Always own them inside a `StatefulWidget` dialog (like `TextPromptDialog`, `EditLotDialog`, `LotActionDialog`, `_LotNamesDialog`) and dispose them in `State.dispose()`.
- **No `onTapOutside` on `TextField` inside `AlertDialog`:** Dismissing the keyboard on pointer-down shifts buttons downward and causes mobile tap misses.
- **Guard `async` submit buttons (`_isSubmitting`):** Prevent double-tap or Enter+tap from submitting twice or stacking confirmation dialogs.
- **Check `Navigator.of(context).canPop()`** before calling `pop()`.
- **Preserve `CallbackShortcuts` focus:** Do not unfocus `HomeShell`'s `_shortcutFocusNode` on body taps.

## 2. Multi-Sheet & Offline Integrity
- **Single sheet vs Multi-sheet startup:**
  - `sheets.length == 1` → open `SpreadsheetScreen` directly.
  - `sheets.length > 1` → open `SheetsHomeScreen` with Recent / Last Changed / Created / Name sort & search.
- **Deleting the last sheet:** Must auto-create a fresh blank default `'Main Sheet'` (`-2`, `-6.5`, `+6.5-9`, 0 data, formulas intact).
- **`deleteSheet` index shift:** Decrement `_activeSheetIndex` when `idx < _activeSheetIndex`.
- **100% Offline INR (`₹`):** No external HTTP calls in `AppState.init()` or `SettingsScreen`.

## 3. Calculation, Validation & Undo Safety
- **Lot 4 (`- Remove`) direct edit:** Reject positive values (`cts > 0`) in `EditLotDialog` when `allowNegativeCts == true`.
- **`isFinite` & upper-bound checks:** Reject `NaN`, `Infinity`, and `> 1e9` in all numeric inputs and Excel imports before `jsonEncode`.
- **No-op history guard:** `addToLot3` and `removeFromLot4` must return early when `cts <= 0`.
- **Out-of-order Undo safety:** Direct overwrites (`updateDirectLot`) and older snapshot undos must mark superseded incremental `add`/`remove` entries as non-undoable.
- **`-0.0` normalization:** `AppFormatters` must normalize `abs() < 1e-9` to `0.0` so `-0.00` never renders.

## 4. Excel Import / Export & PDF
- **`clamp` safety on `< 5` rows:** Never call `clamp(5, rows.length)` when `rows.length < 5`.
- **Respect `AppSettings` decimals** in `buildExcelBytes` (`0.00` vs `0.000`, whole vs `0.00`).
- **Empty `summaryRefs` guard:** Write `0` instead of invalid `SUM(F7:F6)` when `categories` is empty.
- **iPad `sharePositionOrigin`:** Pass the triggering button's `BuildContext` (via `Builder`) instead of the root screen `context`.

## 5. UI Overflows & No Clipped Data
- **Pixel-width column measurement:** `_computeColumnMetrics` must use `TextPainter` with `MediaQuery.textScalerOf(context)` and measure all non-empty cells (including `cts == 0 && rs != 0`), plus `FittedBox(fit: BoxFit.scaleDown)` in cells.
- **375px iPhone safety:** Wrap `Row` titles/badges in `Flexible`/`Expanded` with `TextOverflow.ellipsis`, avoid cramping `SegmentedButton` in `ListTile.trailing`, and use `mainAxisSize: MainAxisSize.min` in `ListTile.trailing` `Column`s.
- **Dispose stale controllers:** Prune `_hScrollCtrls` and `_categoryKeys` when categories/sheets are deleted.

## 6. Automated Verification Command
Run after changes:
```bash
flutter analyze && flutter test
```

## 7. CI / GitHub Actions & iOS Device Notes
- **macOS CI `xcodebuild` output path:** Always pass `-derivedDataPath build/macos` when invoking `xcodebuild` directly in `.github/workflows/build_all_platforms.yml` and locate the `.app` with `find build/macos/Build/Products/Release -maxdepth 1 -name "*.app"`, otherwise `ditto` fails with `Cannot get the real path`.
- **Android CI Maven Central `429 Too Many Requests`:** Keep Google's Maven Central mirror (`https://maven-central.storage-download.googleapis.com/maven2`) before `mavenCentral()` in `android/settings.gradle.kts` & `android/build.gradle.kts`, and keep Gradle caching (`actions/cache@v4`) in `build-android`.
- **GitHub Pages 404 on root URL:** Keep `docs/index.html` present alongside `docs/diamond_lot_calc_policy/index.html`.
- **iOS "Unable to Verify App":** Physical iPhones require trusting the developer profile in **Settings → General → VPN & Device Management** with an active connection to `ppq.apple.com` (switch from restricted Wi-Fi/VPN to Mobile Data if needed).
- **Xcode Debug LLDB logs:** `FlutterView implements focusItemsInRect`, `UIKBDynamicRenderFactory`, `TUIPredictionViewCell`, `cannot add handler to 0 from 0`, and `LSDReadService -54` are harmless Apple iOS system/debugger logs, not app crashes.


