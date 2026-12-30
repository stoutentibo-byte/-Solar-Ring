# Solar Ring — development and beta checklist

Target: `fr965` (Forerunner 965, 454 × 454 AMOLED). Existing artwork and layout retained. The app ID is specific to the beta registered with the account paired to the watch; the earlier beta was uploaded to a different account. Use the current manifest ID and the same developer key for all updates to the new beta. SDK 9.3.1 (2026-12-08) is pinned for reproducible compilation.

## Build

1. Install [Garmin SDK Manager](https://developer.garmin.com/connect-iq/sdk/), sign in with the owner's Garmin account and install SDK 9.3.1 and Forerunner 965 device files (and fonts). No physical watch connection is required. On an authorized Linux build host, `bash scripts/install-sdk.sh /path/to/sdk` can install the compiler alone; it does not install device profiles.
2. Save the RSA 4096 PKCS#8 DER developer signing key privately and use that same key for each beta update. Never put it in Git, a public artifact or a chat transcript. The CI smoke key is disposable and must not sign a release.
3. Install 7-Zip (`7z`, `7zz` or `7zr` on PATH) for release archive verification. Set `CIQ_SDK` to the SDK root and `CIQ_KEY` to the private signing key's absolute path. From the repository root:

```sh
bash scripts/build.sh smoke   # generic compile: not a device test
bash scripts/build.sh device  # real FR965 PRG
bash scripts/build.sh export  # signed store IQ; must build for FR965 first
```

Linux simulator requires the installed profile, fonts, supported graphical environment and native libraries. Run `"$CIQ_SDK/bin/connectiq"`, then `"$CIQ_SDK/bin/monkeydo" Watchface/bin/SolarRing.prg fr965`.

## Verification checklist (v2.7 runs on FR965; v2.8 runtime checks pending)

- V2: rounded digits, slimmer battery/date labels, compact weather/notification icons, four-colour solar ring. The Positioning permission is required for cached Garmin weather location; the app reads existing fixes, caches the latest location in memory, and does not start GPS or transmit coordinates. V2.1 eliminates dynamic vector fonts in favor of a small static Open Sans bitmap font (license in licenses/), simplifies the location lookup to avoid runtime failures, and smoothly interpolates solar and battery colours. Restart the watch after updating graphical resources. V2.2 uses rasterized Roboto from the official Google Fonts source (OFL, see licenses/Roboto-OFL.txt), not a claim that Garmin publishes the exact stock face clock font. Mixed-case date, slightly italic outlined hours and filled inset-outline minutes, slim lower seconds; both ring labels moved ~18px outward. V2.3 increases the radius from 43% to 47.5% of display width; 66×145 custom athletic numerals (Barlow Condensed-based, with rounded custom 0 and 1), outlined hours and clean filled minutes, compact 22px battery and solar labels, stock-inspired rain cloud and sun glyphs. Expanded wet-condition map; all other data logic and gradients retained from verified working v2.1. V2.4 applies stronger silver-to-graphite gradients to digits and a subtle, center-only 360×244 graphite vignette; the AOD remains black and minute-only. V2.5 moves the independent tick-mark radius to 49.4% of screen width, leaving the battery and solar arcs at 47.5%. V2.6 increases arc strokes from four to five pixels and modestly brightens the colour anchors, retaining the smooth gradients. V2.7 mitigates startup crashes by lazy-loading only displayed large glyphs and small icons, using native low-intensity elliptical shading instead of the large background bitmap, and falling back to a safe visible time plus a phase code if a catchable render exception occurs. User confirmed v2.7 operates on the physical FR965; exact earlier crash cause not established without ERA/on-device report. V2.8 is an asset-only style change: fine metallic rims, subtle inner keyline and directional highlights rendered into the original hour/minute masks; no runtime source or layout changes. To regenerate that effect after regenerating typography, run `python scripts/add-bevel.py`. Missing solar data hides the sunrise/sunset placeholder.
- Normal display: portrait 454 × 454, digits unobstructed, seconds tick, date and notification count, battery levels 0/15/30/60/100, all ring colors, next sunrise/sunset and no-weather fallback.
- Simulate 00:00 and 12:00 in both 24-/12-hour modes; sunset, after sunset, midnight and unavailable location/polar conditions. Test stale weather and notification count zero.
- Check memory and check for resource load failure on the device; use the simulator's AMOLED burn-in / low-power tools. In sleep mode only dim minute-resolution text renders, alternating position; no weather polling or per-second updates. Check return to normal display on gesture.
- Actual battery endurance requires testing on the paired physical watch. Compare at least a day on the same display settings; no claim of measured battery savings based solely on code.

## Private beta installation on iPhone

A successful target build and signed package export are prerequisites. With the simulator unavailable on the build host, a private beta can be used for the first runtime test on the watch. Use the [Garmin Connect IQ developer dashboard](https://apps-developer.garmin.com/developer/dashboard) with the same Garmin account used by the paired iPhone. Choose beta/in-development distribution rather than public release. Upload `SolarRing.iq`, fill required listing metadata and provide the private beta download link. For updates, select Upload New Version for the existing beta (retain the same app ID and developer key). Open the link on iPhone and install/sync with the Forerunner 965 using Connect IQ/Garmin Connect. The `.iq` file itself is a store package, not an iPhone sideload file. No public submission is authorized by this beta workflow.

## CI and release signing

GitHub-hosted CI installs Garmin's pinned compiler, generates a throwaway key, and runs a real generic compile. The warning about a missing `fr965` profile is expected there and is not evidence of device compatibility. The optional target-export job is disabled by default; enable only on an isolated, authorized runner labelled `solar-ring-ciq` with `CIQ_SDK`/`CIQ_KEY` configured privately and the `CIQ_PRIVATE_RUNNER_READY` repository variable true. Do not register a signing-capable self-hosted runner on a public repository or expose it to PR code. Prefer the local export commands above until a private, trusted deployment configuration is available.

### Typography regeneration
`python scripts/generate-typography.py --font-dir /path/to/typography` (requires Pillow, NumPy, SciPy and fontTools). The directory needs official Google Fonts [Roboto normal](https://github.com/google/fonts/blob/main/ofl/roboto/Roboto%5Bwdth,wght%5D.ttf) as `roboto.ttf` (SHA256 d7598e12c5dbef095ff8272cfc55da0250bd07fbdecbac8a530b9b277872a134) and [Barlow Condensed Bold Italic](https://github.com/google/fonts/blob/main/ofl/barlowcondensed/BarlowCondensed-BoldItalic.ttf) as `barlow-condensed-bold-italic.ttf` (SHA256 d8694f65cd70c3e5e600ead37657aab0adb5f63b275d0c1f6f4a7046de222145). OFL licenses are included. Rasterization avoids dynamic vector-font allocation. No claims are made that this is Garmin's exact proprietary clock typeface.

To render the non-simulator design preview from the shipped assets: `python scripts/render-preview.py --output preview.png`. Sample values are illustrative (not weather data). Actual Garmin simulator and physical AOD/runtime checks remain separate.
