# Apple App Store Submission Info — Diamond Lot Calc

Is file me **App Store Connect** par app upload karne ke liye saari zaroori details aur step-by-step instructions diye gaye hain.

---

## 1. App Information (App Store Connect)

| Field | Value |
| :--- | :--- |
| **App Name** | `Diamond Lot Calc` |
| **Subtitle** *(max 30 chars)* | `Lot Valuation & Assortment` |
| **Bundle ID** | `com.manavramani.diamondlotcalc` |
| **SKU** | `diamond-lot-calc-001` |
| **Primary Category** | `Business` (or `Utilities`) |
| **Secondary Category** | `Finance` |
| **Version** | `1.0.0` |
| **Build Number** | `1` |
| **Age Rating** | `4+` (No restricted content) |
| **Price** | Free (or as per your choice) |
| **Export Compliance** | `ITSAppUsesNonExemptEncryption = false` (Already configured in `Info.plist`) |

---

## 2. Promotional Text *(max 170 chars)*

> Fast, Excel-style diamond lot & assortment calculator. Manage size categories (-2, -6.5, +6.5-9), weighted averages, live totals, history logs, and instant WhatsApp summary sharing.

---

## 3. Description *(Ready to Copy-Paste)*

**Diamond Lot Calc** is a fast, accurate, spreadsheet-style valuation and assortment calculator built for diamond merchants, brokers, and assortment teams.

**Key Features:**
- **Excel-Style Multi-Size Grid:** Manage `-2`, `-6.5`, `+6.5-9`, and custom size categories with automatic `Cts × Rate = Amount`, weighted average rate, and percentage share calculations.
- **4-Lot Workflow:**
  - **Lot 1 & Lot 2:** Quick direct entry and update with live amount preview.
  - **Lot 3 (+ Add):** Add multiple entries continuously with automatic accumulation and weighted average calculation.
  - **Lot 4 (- Remove):** Deduct carats & amount with safety confirmation and negative-balance warning.
- **Grand Summary & Quick Jump:** View all sizes' totals at a glance, jump directly to any size block, zoom in/out (`50%–150%`), and share formatted summaries directly via WhatsApp or Messages.
- **Complete History & Undo:** Every entry, update, addition, and removal is logged with exact date & time, search, date filters, and one-tap Undo.
- **Customizable Settings:** Switch currency (`₹ INR` / `$ USD`), adjust decimal precision (`0.00` / `0.000`), customize font size, rename sub-lots/sizes, and choose from 5 color themes + Dark Mode.
- **100% Offline & Private:** All data stays securely on your device. No account, no internet, and no tracking required.

---

## 4. Keywords *(max 100 chars, comma-separated)*

`diamond,lot,calculator,assortment,carat,valuation,excel,sheet,rough,polished,rate,stock`

---

## 5. What's New in This Version (1.0.0)

> Initial release of Diamond Lot Calc with multi-size Excel-style spreadsheet, 4-lot workflow, live weighted average calculations, date-wise History with Undo, WhatsApp summary sharing, and customizable themes.

---

## 6. App Privacy & App Review Information

- **Data Collection:** **No Data Collected** (App stores all calculations, history, and settings locally on the device using `SharedPreferences`).
- **Sign-In Required:** No (App works immediately without login).
- **App Review Notes:**
  > "Diamond Lot Calc is an offline spreadsheet calculator for diamond lot valuation. On first launch, 3 empty size tables (-2, -6.5, +6.5-9) are ready for entry. Tap any '+ Enter', '+ Add', or '- Remove' button to enter Carats and Rate and see live weighted averages and totals."
- **Support URL / Privacy Policy URL:** Apni website ya GitHub Pages link yahan add karein (e.g., `https://github.com/MrManavRamani-Flutter/diamond_lot_calc`).

---

## 7. App Store Par Upload Karne Ke Steps (IPA Build)

1. **Paid Apple Developer Account** (`Apple Distribution` certificate & App Store provisioning profile) Xcode me sign-in hona chahiye (`Xcode → Settings → Accounts`).
2. App Store Connect (`https://appstoreconnect.apple.com`) par jakar **`+` → New App** click karein aur Bundle ID `com.manavramani.diamondlotcalc` select karein.
3. Terminal me release build / archive banayein:
   ```bash
   flutter build ipa --release
   ```
   *(Ya Xcode me `open ios/Runner.xcworkspace` → `Product → Archive` → `Distribute App → App Store Connect`.)*
4. Generated `.ipa` (`build/ios/ipa/diamond_lot_calc.ipa`) ko **Transporter** app ya Xcode Organizer se upload karein.
5. App Store Connect me screenshots (iPhone 6.7" / 6.5" & iPad 13" if iPad enabled) add karke **Submit for Review** click karein!

