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

Pushing a `v*` tag does the full release through `.github/workflows/release.yml`. The `release` job archives, signs, notarizes, staples, verifies, and publishes the zip. The `update-cask` job then writes the version and the checksum of the published zip to the tap.

Do not build or upload a release zip by hand, and do not run `gh release create`. The workflow replaces an asset that has the same name, so the cask checksum stops matching the download. This broke 0.3.0 and 0.3.1.

### Repository secrets

- `DEVELOPER_ID_CERT`, `DEVELOPER_ID_CERT_PASSWORD`: the Developer ID certificate and private key as a base64 `.p12`, and its password.
- `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY`: the App Store Connect API key for notarization.
- `HOMEBREW_TAP_TOKEN`: a fine-grained token with **Contents: Read and write** on `4rays/homebrew-tap` only. When it expires, `update-cask` fails but the GitHub release is still published.

### Steps

1. Set the version in three places and commit (`Bump to <version>`). The workflow fails before it publishes if the app or CLI version differs from the tag.
   - `App/Info.plist`: `CFBundleShortVersionString`
   - `CLI/Sources/CommandRouter.swift`: `print("icli <version>")`
   - `Configs/Release.xcconfig`: `MARKETING_VERSION`

2. Push the tag. Ask the user before this step: it makes the release public.

   ```sh
   V=0.4.0
   git push origin main
   git tag -a "v$V" -m "iCLI $V" && git push origin "v$V"
   gh run list --workflow release.yml --limit 1   # get the run ID
   gh run watch <run-id> --exit-status
   ```

   A tag with a hyphen, such as `v0.4.0-beta.1`, publishes a GitHub release but does not update the cask.

3. Edit the generated release notes if needed: `gh release edit "v$V" --notes "..."`. This does not change the zip.

4. Check the result as a user gets it:

   ```sh
   brew update && brew audit --cask --strict --online 4rays/tap/icli
   brew upgrade --cask 4rays/tap/icli && icli --version
   ```

If only `update-cask` fails, fix the cause and run `gh run rerun <run-id> --failed`. Do not rerun the full workflow after the cask is updated, because a new build has a new checksum until `update-cask` finishes.

The app keeps its TCC permissions across releases because the bundle ID (`net.4rays.icli`) and the signing team stay the same.
