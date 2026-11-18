# UniMP bundled resources

Place ordinary uni-app WGT files here (`Apps/<WgtResourceName>.wgt`).

## Dockside (knowledgePlaza) — pack / re-pack

AppID in uni-app `manifest.json`: `__UNI__F8E01B8`

1. Open `4 Tidora-Uni-app/fishing-knowledge` in **HBuilderX 5.24.2026081301** only
   (installed as `/Applications/HBuilderX-5.24.app` — matches UniMP iOS SDK 5.24).
   Do **not** pack with HBuilderX 5.34; it triggers the version-mismatch dialog.
2. Menu: **发行 → App-制作应用 wgt 包**
3. From the Tidora repo root run:
   ```bash
   bash "4 Tidora-Uni-app/pack-dockside-wgt.sh"
   ```
   Or pass the wgt path explicitly:
   ```bash
   bash "4 Tidora-Uni-app/pack-dockside-wgt.sh" "/absolute/path/to/__UNI__F8E01B8.wgt"
   ```
4. Rebuild Tidora in Xcode (`Tidora.xcworkspace`) and open Dockside from the APP.

Each successful script run copies the wgt into `Apps/` and bumps `Info.plist` → `UniMiniApps.knowledgePlaza.ResourceVersion` so the host reinstalls the new package.

Customer Service uses the `customerService` slot the same way.

## Knowledge Plaza API URL

- Production default in the uni-app project: `4 Tidora-Uni-app/fishing-knowledge/config/env.js` → `apiBaseURL`
- When opened from Tidora iOS, the host overrides URL + auth via UniMP `extraData`:
  - `apiBaseURL` from iOS `Info.plist` → `APIBaseURL`
  - `accessToken` from the signed-in Keychain session
- HBuilderX standalone preview: set `apiBaseURL` (and optional `debugAccessToken`) in `config/env.js`
