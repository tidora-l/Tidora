# UniMP bundled resources

Place ordinary uni-app WGT files here (`Apps/<WgtResourceName>.wgt`).

1. Create / open the Knowledge Plaza project as a normal uni-app app in HBuilderX **5.24.2026081301** (match UniMP SDK 5.24).
2. Right click project → Issue → Native App-Local Pack → Generate wgt package.
3. Copy the generated `__UNI__XXXX.wgt` into `Apps/`.
4. Set `Info.plist` → `UniMiniApps` → `knowledgePlaza`:
   - `AppID` = `__UNI__XXXX`
   - `WgtResourceName` = `__UNI__XXXX` (no `.wgt` suffix)
   - `ResourceVersion` = bump when replacing the WGT

Customer Service uses the `customerService` slot the same way.

## Knowledge Plaza API URL

- Production default in the uni-app project: `4 Tidora-Uni-app/fishing-knowledge/config/env.js` → `apiBaseURL`
- When opened from Tidora iOS, the host overrides URL + auth via UniMP `extraData`:
  - `apiBaseURL` from iOS `Info.plist` → `APIBaseURL`
  - `accessToken` from the signed-in Keychain session
- HBuilderX standalone preview: set `apiBaseURL` (and optional `debugAccessToken`) in `config/env.js`
