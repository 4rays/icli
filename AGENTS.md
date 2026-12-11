# AGENTS.md

## Build and test

```sh
make build                 # tuist generate, then the iCLI-Release scheme (icli first, then the app)
make install               # build, then install to ~/.local/lib/icli with ~/.local/bin/icli
xcodebuild -workspace iCLI.xcworkspace -scheme icli -configuration Debug \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath .build/xcode test
```

Release builds sign with **Developer ID Application: Four Rays AB (RGS98ZRDY6)**. Debug builds sign with an Apple Development certificate for team `HCTW65QDC4`.

The app embeds the CLI at `iCLI.app/Contents/Resources/bin/icli`, and the agent skill (`skills/cli/SKILL.md`) at `iCLI.app/Contents/Resources/icli-skill.md`. `icli skill` prints that copy. When you change commands or options, update `skills/cli/SKILL.md` in the same change. Tuist adds no cross-project dependency for a command-line tool, so the `iCLI-Release` workspace scheme builds `icli` before the app in manual order. Do not build or archive the `iCLI` app scheme alone: its "Embed CLI Binary" phase fails when the CLI is missing.

## Release

A release is a notarized `iCLI-<version>.zip` on the GitHub release `v<version>` of `4rays/icli`, plus a cask update in `4rays/homebrew-tap` (`Casks/icli.rb`).

### Prerequisites

- The Developer ID certificate and its private key: `security find-identity -v -p codesigning` lists `Developer ID Application: Four Rays AB (RGS98ZRDY6)`. Xcode can show the Account Holder as "Admin" and refuse to create this certificate ("This operation can only be performed by the Account Holder"). In that case, export it as a `.p12` from a Mac that has it, or create it on developer.apple.com with a CSR from Keychain Access.
- `asc` with the Four Rays App Store Connect API key: `asc auth status` lists the `4rays` credential. Notarization uses this key; no `notarytool` keychain profile is needed.
- `gh` signed in with push access to `4rays/icli`, and a clone of `4rays/homebrew-tap`.

### Steps

1. Set the version in three places and commit (`Bump to <version>`):
   - `App/Info.plist`: `CFBundleShortVersionString`
   - `CLI/Sources/CommandRouter.swift`: `print("icli <version>")`
   - `Configs/Release.xcconfig`: `MARKETING_VERSION`

2. Archive and export with Developer ID. The export signs the nested CLI with a secure timestamp and the hardened runtime, and removes `get-task-allow`. A plain `xcodebuild build` keeps `get-task-allow` and an ad-hoc signed CLI, and notarization rejects both.

   ```sh
   V=0.3.0
   OUT=.build/release
   rm -rf "$OUT" && tuist generate --no-open
   xcodebuild -workspace iCLI.xcworkspace -scheme iCLI-Release -configuration Release \
     -destination "generic/platform=macOS" -derivedDataPath .build/xcode \
     -archivePath "$OUT/iCLI.xcarchive" archive
   xcodebuild -exportArchive -archivePath "$OUT/iCLI.xcarchive" \
     -exportPath "$OUT/export" -exportOptionsPlist Configs/ExportOptions.plist
   ```

3. Zip, notarize, staple, and zip again. The final zip must contain the stapled app.

   ```sh
   APP="$OUT/export/iCLI.app"
   ditto -c -k --keepParent "$APP" "$OUT/iCLI-$V.zip"
   asc notarization submit --file "$OUT/iCLI-$V.zip" --wait   # status must be "Accepted"
   xcrun stapler staple "$APP"
   rm "$OUT/iCLI-$V.zip" && ditto -c -k --keepParent "$APP" "$OUT/iCLI-$V.zip"
   ```

   If notarization fails, read the log with `asc notarization log --id <submission-id>`.

4. Check the zip as a user gets it:

   ```sh
   mkdir "$OUT/check" && ditto -x -k "$OUT/iCLI-$V.zip" "$OUT/check"
   spctl -a -vv "$OUT/check/iCLI.app"               # accepted, source=Notarized Developer ID
   xcrun stapler validate "$OUT/check/iCLI.app"
   "$OUT/check/iCLI.app/Contents/Resources/bin/icli" --version
   codesign -d --entitlements - "$OUT/check/iCLI.app" # no get-task-allow
   shasum -a 256 "$OUT/iCLI-$V.zip"
   ```

5. Publish. Ask the user before this step: it pushes and makes the release public.

   ```sh
   git push origin main
   git tag -a "v$V" -m "iCLI $V" && git push origin "v$V"
   gh release create "v$V" "$OUT/iCLI-$V.zip" --title "iCLI $V" --notes "..."
   curl -sL "https://github.com/4rays/icli/releases/download/v$V/iCLI-$V.zip" | shasum -a 256
   ```

6. Update the tap. In the `4rays/homebrew-tap` clone, pull, then set `version` and `sha256` in `Casks/icli.rb`:

   ```sh
   brew style Casks/icli.rb
   git commit -am "Update icli to $V" && git push
   brew update && brew audit --cask --strict --online 4rays/tap/icli
   brew upgrade --cask 4rays/tap/icli && icli --version
   ```

The app keeps its TCC permissions across releases because the bundle ID (`net.4rays.icli`) and the signing team stay the same.
