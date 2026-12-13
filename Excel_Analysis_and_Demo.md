# Excel Analysis, Formula Breakdown & Calculation Demo

**Files Analyzed:**
1. `S Thesiya 13.xlsx` — **Blank Template** (Master format, koi input data nahi hai)
2. `S Thesiya 13 (1).xlsx` — **Filled Sample File** (Same template, jisme Row 3 aur Row 4 me sample data bhara gaya hai)

Dono files me **1 hi sheet (`Sheet1`)** hai, jisme **59 Rows** aur **53 Columns (`A` se `BA`)** hain. Dono files ke **saare formulas 100% same hain** — sirf `S Thesiya 13 (1).xlsx` me 14 input cells me numbers dale gaye hain.

---

## 1. Sheet ka Structure (Ye Excel Kis Baare Me Hai?)

Ye sheet **Diamond / Lot Valuation & Assortment** (Carats × Rate = Amount) calculate karne ke liye banayi gayi hai. Isme **3 main size/sieve categories** hain, aur har category ke andar **4 sub-lots (grades)** ki entry hoti hai:

| Block | Category Name | Columns Range | Sr. No. Column | 4 Sub-Lots (Har ek me `Cts`, `Rs`, `Amt`) | Row Total & Avg Columns |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Block 1** | **`-2`** | `A` to `Q` | `A` (`1`–`45`) | `(B,C,D)`, `(E,F,G)`, `(H,I,J)`, `(K,L,M)` | `N` (Total Cts), `O` (Avg Rs), `P` (Total Amt), `Q` (%) |
| **Block 2** | **`-6.5`** | `S` to `AI` | `S` (`1`–`45`) | `(T,U,V)`, `(W,X,Y)`, `(Z,AA,AB)`, `(AC,AD,AE)` | `AF` (Total Cts), `AG` (Avg Rs), `AH` (Total Amt), `AI` (%) |
| **Block 3** | **`+6.5`** (`+6.5-9` in summary) | `AK` to `BA` | `AK` (`1`–`45`) | `(AL,AM,AN)`, `(AO,AP,AQ)`, `(AR,AS,AT)`, `(AU,AV,AW)` | `AX` (Total Cts), `AY` (Avg Rs), `AZ` (Total Amt), `BA` (%) |

- **Rows `3` to `47`:** 45 entry rows (Sr. No. `1` se `45` tak).
- **Row `48`:** Har column ka **Total** (`SUM` of Rows `3:47`) aur har block ka **Overall Avg Rate**.
- **Row `49`:** Har individual sub-lot ka **Weighted Average Rate** (`Total Amt ÷ Total Cts`).
- **Rows `54` to `59` (Columns `E` to `I`):** **Grand Summary Table** jo teeno blocks (`-2`, `-6.5`, `+6.5-9`) ko ek jagah jodkar final average rate aur % share dikhata hai.

---

## 2. Har Formula Kaise Kaam Karta Hai? (Step-by-Step Logic)

Sheet me har jagah 5 basic formulas use huye hain:

1. **Sub-Lot Amount (`Amt`):**
   - Formula (e.g., `D3`): `=SUM(B3*C3)`
   - Matlab: `Cts × Rs` = us sub-lot ki total kimat.
2. **Row Total Carats (`Total Cts`):**
   - Formula (e.g., `N3`): `=SUM(B3+E3+H3+K3)`
   - Matlab: Ek row ke chaaro sub-lots ke `Cts` ka total.
3. **Row Total Amount (`Total Amt`):**
   - Formula (e.g., `P3`): `=SUM(D3+G3+J3+M3)`
   - Matlab: Ek row ke chaaro sub-lots ke `Amt` ka total.
4. **Weighted Average Rate (`Avg Rs`):**
   - Formula (e.g., `O3`): `=SUM(P3/N3)`
   - Matlab: `Total Amt ÷ Total Cts`. (Agar `N3 = 0` ho to Excel `#DIV/0!` error dikhata hai).
5. **Weight Percentage (`%`):**
   - Formula (e.g., `Q3`): `=SUM(N3/N48)`
   - Matlab: Is row ka `Cts` poore block ke total `Cts` (`N48`) ka kitna percent hai.

### Summary Table Formulas (Rows `54`–`59`, Columns `E`–`I`)

| Row | Category (`E`) | Total Cts (`F`) | Avg Rate (`G`) | Total Amt (`H`) | Weight % (`I`) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **54** | `-2` | `=SUM(N48)` | `=SUM(H54/F54)` | `=SUM(P48)` | `=SUM(F54/F58)` |
| **55** | `-6.5` | `=SUM(AF48)` | `=SUM(H55/F55)` | `=SUM(AH48)` | `=SUM(F55/F58)` |
| **56** | `+6.5-9` | `=SUM(AX48)` | `=SUM(H56/F56)` | `=SUM(AZ48)` | `=SUM(F56/F58)` |
| **57** | *(Blank)* | *(Blank)* | *(Blank)* | `=G57*F57` | *(Blank)* |
| **58** | **Grand Total** | `=SUM(F54:F56)` | — | `=SUM(H54:H56)` | — |
| **59** | **Final Avg Rs** | — | — | `=SUM(H58/F58)` | — |

---

## 3. Complete Calculation Demo (From `S Thesiya 13 (1).xlsx`)

`S Thesiya 13 (1).xlsx` me **Row 3** aur **Row 4** me data dala gaya hai. Chaliye dekhte hain ki Excel ne har number kaise calculate kiya:

### A. Block 1: `-2` (Columns `A`–`Q`)

**Row 3 (Sr. No. 1):**
- Sub-Lot 1 (`B3, C3`): `100.33 Cts × ₹10,001` → **`D3 = ₹10,03,400.33`**
- Sub-Lot 2 (`E3, F3`): `100.20 Cts × ₹15,000` → **`G3 = ₹15,03,000.00`**
- Sub-Lot 3 & 4: Empty (`0`)
- **Row 3 Total Cts (`N3`):** `100.33 + 100.20 = 200.53 Cts`
- **Row 3 Total Amt (`P3`):** `10,03,400.33 + 15,03,000.00 = ₹25,06,400.33`
- **Row 3 Avg Rate (`O3`):** `25,06,400.33 ÷ 200.53 = ₹12,498.88 / Ct`
- **Row 3 % (`Q3`):** `200.53 ÷ 701.03 = 28.61%` (display format `0%` hone se `29%` dikhta hai)

**Row 4 (Sr. No. 2):**
- Sub-Lot 1 (`B4, C4`): `200.20 Cts × ₹12,000` → **`D4 = ₹24,02,400.00`**
- Sub-Lot 2 (`E4, F4`): `300.30 Cts × ₹17,000` → **`G4 = ₹51,05,100.00`**
- **Row 4 Total Cts (`N4`):** `200.20 + 300.30 = 500.50 Cts`
- **Row 4 Total Amt (`P4`):** `24,02,400.00 + 51,05,100.00 = ₹75,07,500.00`
- **Row 4 Avg Rate (`O4`):** `75,07,500.00 ÷ 500.50 = ₹15,000.00 / Ct`
- **Row 4 % (`Q4`):** `500.50 ÷ 701.03 = 71.39%` (display format `0%` hone se `71%` dikhta hai)

**Block `-2` Totals (Row 48 & Row 49):**
- Sub-Lot 1 Total: `B48 = 300.53 Cts`, `D48 = ₹34,05,800.33`, Avg Rate `D49 = 34,05,800.33 ÷ 300.53 = ₹11,332.65`
- Sub-Lot 2 Total: `E48 = 400.50 Cts`, `G48 = ₹66,08,100.00`, Avg Rate `G49 = 66,08,100.00 ÷ 400.50 = ₹16,499.63`
- **Block `-2` Grand Total:** `N48 = 701.03 Cts`, `P48 = ₹1,00,13,900.33`, **Avg Rate (`O48` / `P49`) = `₹14,284.55 / Ct`**

---

### B. Block 2: `-6.5` (Columns `S`–`AI`)

**Row 3 (Sr. No. 1):**
- Sub-Lot 1 (`T3, U3`): `20.20 Cts × ₹18,000` → **`V3 = ₹3,63,600.00`**
- **Row 3 Total (`AF3, AH3, AG3, AI3`):** `20.20 Cts`, `₹3,63,600.00`, Avg `₹18,000.00`, Share `100%`
- Row 4: Empty (`AF4 = 0`, `AG4 = #DIV/0!`)
- **Block `-6.5` Grand Total (Row 48):** `AF48 = 20.20 Cts`, `AH48 = ₹3,63,600.00`, **Avg Rate (`AG48`) = `₹18,000.00 / Ct`**

---

### C. Block 3: `+6.5` / `+6.5-9` (Columns `AK`–`BA`)

**Row 3 (Sr. No. 1):**
- Sub-Lot 1 (`AL3, AM3`): `30.30 Cts × ₹16,000` → **`AN3 = ₹4,84,800.00`**
- **Row 3 Share (`BA3`):** `30.30 ÷ 50.50 = 60%`

**Row 4 (Sr. No. 2):**
- Sub-Lot 1 (`AL4, AM4`): `20.20 Cts × ₹14,000` → **`AN4 = ₹2,82,800.00`**
- **Row 4 Share (`BA4`):** `20.20 ÷ 50.50 = 40%`

**Block `+6.5` Grand Total (Row 48):**
- `AX48 = 50.50 Cts`, `AZ48 = ₹7,67,600.00`, **Avg Rate (`AY48`) = `₹15,200.00 / Ct`**

---

### D. Final Grand Summary Demo (Rows `54`–`59`)

| Category | Total Cts (`F`) | Avg Rate (`G`) | Total Amount (`H`) | Share % (`I`) |
| :--- | ---: | ---: | ---: | ---: |
| **`-2`** (Row 54) | `701.03` | `₹14,284.55` | `₹1,00,13,900.33` | `90.84%` (`701.03 ÷ 771.73`) |
| **`-6.5`** (Row 55) | `20.20` | `₹18,000.00` | `₹3,63,600.00` | `2.62%` (`20.20 ÷ 771.73`) |
| **`+6.5-9`** (Row 56) | `50.50` | `₹15,200.00` | `₹7,67,600.00` | `6.54%` (`50.50 ÷ 771.73`) |
| **Grand Total (Row 58)** | **`771.73`** | — | **`₹1,11,45,100.33`** | `100.00%` |
| **Final Avg Rate (Row 59)** | — | — | **`₹14,441.71 / Ct`** (`1,11,45,100.33 ÷ 771.73`) | — |

---

## 4. Is Sheet Ko Aur Behtar Kaise Bana Sakte Hain? (Simple Improvements)

1. **`#DIV/0!` Error Hatayein (`IFERROR` lagayein):**
   - Abhi khali rows me `#DIV/0!` dikhta hai kyunki `0` se divide ho raha hai.
   - **Solution:** Har division formula ko `=IFERROR(P3/N3, 0)` ya `=IF(N3=0, 0, P3/N3)` kar dein. Isse sheet ekdum clean dikhegi.

2. **Extra `SUM()` Hatakar Simple Formulas Likhein:**
   - Abhi `=SUM(B3*C3)` ya `=SUM(P3/N3)` likha hai. Multiply ya divide karne ke liye `SUM` ki zaroorat nahi hoti.
   - **Solution:** Seedha `=B3*C3` aur `=P3/N3` likhein. Formula fast aur samajhne me aasan ho jayega.

3. **Row 57 Ka Bug Fix Karein:**
   - Summary table me Row 57 me `H57 = G57*F57` formula hai, lekin Grand Total (`F58` aur `H58`) sirf `54:56` ko jodta hai — Row 57 ko chhod deta hai!
   - **Solution:** Agar Row 57 me extra category dalni hai, to `F58` ko `=SUM(F54:F57)` aur `H58` ko `=SUM(H54:H57)` karein. Agar nahi chahiye, to Row 57 hata dein.

4. **4 Sub-Lots Ke Naam Likhein (Sub-Headers):**
   - Abhi teeno blocks me 4 baar `Cts | Rs | Amt` likha hai, par ye nahi likha ki kaunsa column kis quality/grade ka hai (jaise `Grade A`, `Grade B`, `Makeable`, `Rejection` etc.).
   - **Solution:** Row 2 ke upar ek row add karke chaaro sub-lots ko naam dein taaki galat column me entry na ho.

5. **Header Name Same Rakhein (`+6.5` vs `+6.5-9`):**
   - Upar `AK1` me `+6.5` likha hai aur neeche summary `E56` me `+6.5-9` likha hai. Dono jagah ek hi naam rakhein.

6. **Percentage (`%`) aur Number Formatting Sudharein:**
   - Abhi `%` columns (`Q`, `AI`, `BA`, `I54:I56`) me `0%` format hai, jisse `2.62%` round hokar `3%` dikhta hai aur `90.84%` round hokar `91%` dikhta hai. Isse `0.00%` kar dein.
   - `Cts` me sab jagah `0.00` aur `Rs`/`Amt` me comma format (`#,##0`) lagayein taaki bade numbers (jaise `1,11,45,100`) padhna aasan ho.

7. **Input Cells ko Color-Code aur Formula Cells ko Lock Karein:**
   - Jin cells me data bharna hai (`Cts` aur `Rs`) unhe halka blue/yellow color dein, aur formula cells ko **Protect Sheet** se lock kar dein taaki galti se koi formula delete na ho.
   - **Freeze Panes** lagayein (Row 2 ke neeche) taaki neeche scroll karte waqt headings hamesha dikhti rahein.

