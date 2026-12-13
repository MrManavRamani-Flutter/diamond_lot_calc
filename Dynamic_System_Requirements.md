# Dynamic Management System — Required Data & Structure

Is document me wo saara **data, structure, aur business rules** arrange kiya gaya hai jo aapke current Excel ([S Thesiya 13.xlsx](file:///Users/manavramani/Desktop/excel_app_cal/S%20Thesiya%2013.xlsx) aur [S Thesiya 13 (1).xlsx](file:///Users/manavramani/Desktop/excel_app_cal/S%20Thesiya%2013%20%281%29.xlsx)) ko ek **Dynamic System** me badalne ke liye zaroori hai.

---

## 1. Core Data Structure (Kya-Kya Data Manage Karna Hoga?)

Abhi aapki sheet me sirf `Sr. No.`, `Cts`, aur `Rs` hai. Dynamic system ke liye data ko **4 levels** me arrange karna hoga:

### Level 1: Lot / Sheet Header (Master Entry)
Har nayi calculation ya file ke liye basic details:
- **Lot / Kapan No.** (e.g., `K-101` ya `S Thesiya 13`)
- **Date** (Entry date)
- **Party / Broker Name** *(optional)*
- **Currency** (`INR ₹` ya `USD $` + Dollar Rate, agar chahiye)
- **Remarks / Notes** *(optional)*

### Level 2: Size / Sieve Categories (Dynamic Blocks)
Abhi Excel me 3 fixed blocks hain (`-2`, `-6.5`, `+6.5-9`). Dynamic system me aap:
- Nayi size category **Add / Rename / Delete** kar sakenge (e.g., `-2`, `-6.5`, `+6.5-9`, `+9`, `+11`, etc.).
- Har category ka apna **Total Cts**, **Weighted Avg Rate**, **Total Amt**, aur **Overall % Share** auto-calculate hoga.

### Level 3: Sub-Lots / Quality Grades (Columns inside each Size)
Abhi har size ke andar **4 unnamed sub-lots** (`Cts | Rs | Amt`) hain. Dynamic banane ke liye:
- Har sub-lot ka **Proper Name** hona chahiye (e.g., `Grade A`, `Grade B`, `Grade C`, `Rejection` ya `Makeable`, `Sawable`, etc.).
- Aap zaroorat ke hisaab se **2, 4, 6 ya jitne chahein utne sub-lots** rakh sakenge.

### Level 4: Entry Rows (Packet / Line Items)
Abhi sirf 45 rows fixed hain (`1` se `45`). Dynamic system me:
- **Unlimited rows** add/delete ho sakengi.
- Har row me:
  - `Sr. No.` (Auto-generated)
  - `Packet / Tag No.` *(optional)*
  - Har sub-lot ka `Cts` aur `Rs` (User input)
  - Har sub-lot ka `Amt` (Auto: `Cts × Rs`)
  - Row ka `Total Cts`, `Avg Rate`, `Total Amt`, aur `Block %` (Auto-calculated, bina `#DIV/0!` error ke).

---

## 2. Dynamic Calculation Rules (Auto-Formulas)

| Field | Formula / Rule | Empty / Zero Handling |
| :--- | :--- | :--- |
| **Sub-Lot Amount** | `Cts × Rs` | `0` |
| **Row Total Cts** | Sum of all Sub-Lot `Cts` in that row | `0.00` |
| **Row Total Amt** | Sum of all Sub-Lot `Amt` in that row | `0` |
| **Row Avg Rate** | `Row Total Amt ÷ Row Total Cts` | `0` (No `#DIV/0!`) |
| **Row Weight %** | `(Row Total Cts ÷ Category Total Cts) × 100` | `0.00%` |
| **Category Total** | Sum of all rows in that Size Category | `0` |
| **Category Avg Rate** | `Category Total Amt ÷ Category Total Cts` | `0` |
| **Grand Total Cts** | Sum of all Categories' `Total Cts` | `0.00` |
| **Grand Total Amt** | Sum of all Categories' `Total Amt` | `0` |
| **Final Weighted Avg Rate** | `Grand Total Amt ÷ Grand Total Cts` | `0` |
| **Category Share %** | `(Category Total Cts ÷ Grand Total Cts) × 100` | `0.00%` |

---

## 3. Extra Features Jo Dynamic System Me Zaroori Hote Hain

1. **Save & Load Lots (History):**
   - Har lot ko save kar sakein, purane lots search karke edit ya duplicate kar sakein.
2. **Excel Import & Export:**
   - Purani `.xlsx` file upload karke data load karna, aur nayi calculation ko `.xlsx` ya `.pdf` me download/print karna.
3. **Live Dashboard & Filters:**
   - Upar hi Grand Total (`Cts`, `Avg Rs`, `Total Amt`) aur har category ka breakdown live dikhe.
4. **Error-Free Validation:**
   - Negative numbers ya text galat cell me na ja sake, aur formula cells lock rahein.

---

## 4. Aap Se Chahiye Ye Final Details (Next Step Se Pehle)

Aage ka system banane ke liye bas in **6 chhote sawalon** ka jawab de dein:

1. **Platform:** Aapko ye kis roop me chahiye?
   - **Web App** (Browser me chalne wala interactive app + Excel Export), ya
   - **Dynamic Excel File** (Improved `.xlsx`), ya **Dono**?
2. **4 Sub-Lots ke Naam:** Har size ke andar jo 4 columns (`Cts | Rs | Amt`) hain, unke **exact naam** kya rakhne hain? (Ya aap khud edit kar sakein?)
3. **Size Categories:** Sirf `-2`, `-6.5`, `+6.5-9` rakhni hain, ya user naye sizes add/remove kar sake?
4. **Currency & Decimals:**
   - Sirf `₹ (INR)` chahiye ya `$ (USD)` bhi?
   - `Cts` me `2` decimals (`0.00`) chahiye ya `3` (`0.000`)?
5. **Extra Fields:** Har row ya lot me `Date`, `Party Name`, `Packet No.`, ya `Brokerage/Discount %` jaisa kuch add karna hai?
6. **Row 57 (Summary):** Summary table me jo blank Row 57 hai (`H57 = G57*F57`), wo kis cheez ke liye thi — use rakhna hai ya hatana hai?

