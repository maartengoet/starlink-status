# Release Checklist

Starlink Status releases should be signed with a Developer ID Application certificate, notarized by Apple, stapled, zipped, and uploaded to GitHub Releases.

## One-Time Apple Setup

Use the same Apple notarization keychain profile as the other apps in this account.

```sh
xcrun notarytool store-credentials spotlite-notary \
  --apple-id "APPLE_ID_EMAIL" \
  --team-id "TEAM_ID" \
  --password "APP_SPECIFIC_PASSWORD"
```

## Build a Signed Release ZIP

```sh
scripts/release_notarized_zip.sh 0.1.1
```

The script builds `build/Starlink Status.app`, signs it with the first available `Developer ID Application` identity, submits it for notarization, staples the ticket, verifies Gatekeeper assessment, and writes:

```text
build/release/StarlinkStatus-v0.1.1-macos.zip
```

If you have multiple Developer ID identities, set the exact one:

```sh
STARLINK_STATUS_DEVELOPER_ID_IDENTITY="Developer ID Application: Name (TEAMID)" \
  scripts/release_notarized_zip.sh 0.1.1
```

## GitHub Release

Upload the final ZIP to the matching GitHub release. Homebrew casks should use the notarized ZIP URL and its SHA-256.
