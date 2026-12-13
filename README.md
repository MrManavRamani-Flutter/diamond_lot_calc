# Diamond Lot Calc

Cross-platform Flutter app (**Android, iOS, Windows, macOS**) for diamond lot valuation & assortment with live Excel formulas, History tracking, dynamic Settings, and Excel/PDF export.

## GitHub Actions (Auto-Build & Direct Download Setup for All Platforms)

Workflow file: [`.github/workflows/build_all_platforms.yml`](.github/workflows/build_all_platforms.yml)

It automatically builds:
- **Android:** `Diamond_Lot_Calc_Android.apk`
- **Windows:** `Diamond_Lot_Calc_Windows.zip`
- **macOS:** `Diamond_Lot_Calc_macOS.zip`
- **iOS:** `Diamond_Lot_Calc_iOS_Unsigned.ipa`

### How to Publish a Release Link to Share with Anyone:
1. Push your code to GitHub (`git push -u origin main`).
2. Either:
   - Go to **GitHub → Actions → Build & Release All Platforms → Run workflow** (with `create_release` checked), **OR**
   - Push a version tag:
     ```bash
     git tag v1.0.0
     git push origin v1.0.0
     ```
3. Open **GitHub → Releases** to get direct download links for all 4 platforms!

## Local CLI Build (macOS / Android / iOS)
```bash
chmod +x scripts/build_all.sh
./scripts/build_all.sh
```
All outputs will be saved in `./dist/`.
