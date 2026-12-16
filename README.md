# Blox — a local Roblox roleplay companion

Blox is a native SwiftUI iOS app that reads **public** Roblox data and layers a
**local-only** roleplay identity on top. Import any public profile, browse its
avatar, outfits, groups, and experiences, then build your own looks and
inventory without signing in to Roblox or changing anything on Roblox's
servers.

This repository is a complete from-scratch rebuild of the original
`roblox-larp.ipa`, which shipped only a compiled binary. Everything here is
source: Swift models, networking, persistence, design system, views, fonts,
assets, and the Xcode project.

> Blox is unofficial and not affiliated with Roblox Corporation. Public data
> belongs to its owners and is subject to Roblox's terms.

---

## What it does

### Public data (read-only)
- **Username import** with exact lookup and a search fallback, so typos and
  renamed accounts resolve to the right user.
- **Profiles**: display name, username, description, created date, verified
  badge, follower/following counts, and public groups.
- **Avatars**: full-body renders, headshots, equipped assets, avatar scales,
  and saved outfits from the public avatar API, plus a real-time 3D preview
  you can rotate and zoom.
- **Experiences**: public game details, thumbnails, creator info, and stats.
- **Marketplace**: catalog search and item details, including creator, price,
  and limited status.
- **Communities**: public groups listed on imported profiles.
- **Friends**: current avatars for friends when a public source is available
  (see [Friends and privacy](#friends-and-privacy)).

### Local-only layer
- Local display name, username, about text, status, custom badges, and counts.
- Saved appearance presets ("looks") in a local inventory.
- Custom profile photo from the photo library.
- Pretend Robux balance, purchases, trades, and a transaction ledger.
- Local chats, community memberships, moments, and notifications.
- Everything persists across launches in
  `Application Support/Blox/store.json`.

Imported profiles keep their real public names, counts, and avatars. Applying a
look changes your **local preview** only; it never claims ownership of an item
or writes to Roblox.

The avatar editor is a live SceneKit model, not a flat drawing: drag to spin
it, pinch to zoom, and every color, scale, and equipped item updates the model
immediately. Roblox does not serve avatar meshes or clothing textures to
anonymous clients, so the body is rebuilt locally from public data (body
colors, scale values, asset types) and equipped items color it using the
dominant color sampled from their catalog artwork. It is a faithful blocky
stand-in, not a byte-for-byte copy of Roblox's mesh.

---

## Requirements

- macOS 14 or newer
- Xcode 15 or newer (iOS 17 SDK)
- An iPhone or iPad on iOS 17+ for device installs, or the iOS 17 simulator
- Optional: a free or paid Apple Developer team for device signing

The repo can be edited on Windows, but **building an IPA requires macOS and
Xcode**. There is no Swift/iOS toolchain on Windows.

---

## Build

### Xcode (recommended)

1. Open `Blox.xcodeproj`.
2. Select the **Blox** target → **Signing & Capabilities**.
3. Pick your team and, if needed, change the bundle identifier from
   `com.blox.companion` to something unique to you.
4. Choose an iOS 17 simulator or a connected device and press **Run**.

The project is set to Swift 5 language mode with minimal strict concurrency,
which matches the app's `@MainActor` store and `actor` networking split.

### Command line

```bash
chmod +x scripts/build-ipa.sh

# Signed archive + export (uses your Xcode signing setup)
./scripts/build-ipa.sh --team YOURTEAMID

# Or with the team already configured in Xcode
./scripts/build-ipa.sh

# Unsigned IPA for Sideloadly / AltStore / TrollStore
./scripts/build-ipa.sh --unsigned --clean
```

Outputs:
- `build/export/Blox.ipa` for signed builds
- `build/Blox-unsigned.ipa` for unsigned builds

`--method` accepts `development` (default), `ad-hoc`, or `app-store-connect`
(older Xcode: `app-store`).

An unsigned IPA cannot be installed by itself. Sign it with a sideloading tool,
or use the signed flow for a normal device install.

### GitHub Actions (macOS runner, no Mac needed)

`.github/workflows/build-ipa.yml` builds an unsigned IPA on a GitHub-hosted
macOS runner. It runs on every push to `main`, on pull requests (build + artifact
only), and on demand from **Actions → Build IPA → Run workflow**.

The workflow:

1. Runs the project validation and audit scripts.
2. Builds `Blox.xcodeproj` for `generic/platform=iOS` in Release with code
   signing disabled.
3. Strips ad-hoc signatures and packages `Payload/Blox.app` into
   `Blox-unsigned.ipa` with `ditto`.
4. Uploads the **Blox-unsigned-ipa** artifact (kept 30 days).
5. On `main`, publishes a GitHub Release tagged `build-<run number>` with
   `Blox-unsigned.ipa` and its `.sha256` attached.

Grab the IPA from the run summary, the Actions artifact, or the Releases page
(`…/releases/latest/download/Blox-unsigned.ipa`), then sign it with Sideloadly,
AltStore, or TrollStore.

### Regenerating project or assets

```bash
python3 scripts/generate-assets.py      # icon + colors (requires Pillow)
python3 scripts/generate-xcodeproj.py   # Xcode project + shared scheme
python3 scripts/validate-project.py     # structural sanity checks
python3 scripts/audit-symbols.py        # icon/color/font/spacing references
python3 scripts/audit-store-api.py      # store and API member references
python3 scripts/audit-duplicate-types.py # duplicate top-level type names
```

`Blox.xcodeproj` is committed, so you only need these scripts after adding or
removing Swift files. `project.yml` is an optional XcodeGen alternative:

```bash
brew install xcodegen
xcodegen generate
```

---

## Friends and privacy

Roblox does not expose another user's friend list to signed-out requests.
`friends.roblox.com/v1/users/{id}/friends` and `/friends/find` both return
**403** anonymously. Blox therefore:

1. Tries the public friend endpoints.
2. Falls back to an optional proxy URL you set in
   **Account menu → Settings → Friends proxy**.
3. If neither works, friends stay empty with an explanatory state instead of
   inventing data.

A compatible proxy should accept `GET {proxy}?userId=<id>` and return one of:

- the public friends payload, `{ "data": [ { "id": 1, "name": "…", "displayName": "…" } ] }`
- a plain array of friend objects, or
- a plain array of user IDs.

Blox also tries the mirrored path `{proxy}/v1/users/{id}/friends` when the
query-style response is empty. Blox never sends credentials, cookies, or tokens
to the proxy; only the public user ID.

---

## Project structure

```
Blox/
  App/        AppStore (state + actions), BloxApp entry point, RootView router
  Design/     Theme, icons (BuilderIcons), components, cards, 3D avatar rig
  Models/     Domain models + Roblox API DTOs
  Services/   RobloxAPI actor, JSON persistence, image cache
  Resources/  BuilderSans + BuilderIcons fonts, Assets.xcassets
  Views/      Home, Marketplace, Create, Robux, Profile, Friends, Import,
              Appearance editor, Inventory, Item/Game/Outfit detail, Search,
              Chats, Account menu, Settings, Notifications, Transactions,
              Trades, Communities, Moments, Edit profile, Learn
Config/
  Info.plist          Bundle metadata, fonts, launch screen, portrait-only
  ExportOptions.plist Export settings for the build script
scripts/
  build-ipa.sh        Archive/export or unsigned IPA packaging
  generate-assets.py  App icon and color sets
  generate-xcodeproj.py
  validate-project.py
  audit-symbols.py    Static check of design-system references
  audit-store-api.py  Static check of store/API member references
  audit-duplicate-types.py
```

Key architecture notes:
- `AppStore` is `@MainActor` and owns all mutable app state.
- `RobloxAPI` is an `actor`, so retries, CSRF handling, and decoding stay off
  the main thread.
- `Persistence` writes a single JSON snapshot atomically; images are cached
  separately.
- The design system adapts to light and dark mode and uses the bundled Builder
  Sans/Builder Icons fonts from the original app.

---

## API behavior and limits

Blox uses documented public endpoints:

| Area | Host |
| --- | --- |
| Users, search | `users.roblox.com` |
| Avatars, outfits | `avatar.roblox.com` |
| Thumbnails | `thumbnails.roblox.com` |
| Friends | `friends.roblox.com` |
| Groups | `groups.roblox.com` |
| Experiences | `games.roblox.com` |
| Catalog | `catalog.roblox.com` |
| Discovery/search | `apis.roblox.com` |

Notable constraints handled in code:
- Catalog `v2/search/items/details` rejects an empty `Keyword`; Blox falls back
  to the deprecated `v1` endpoint for category-only browsing.
- Catalog page limits must be one of `10, 28, 30, 60, 120`.
- Friend endpoints are private without authentication (see above).
- Roblox can change or rate-limit public APIs at any time. Failures surface as
  retryable error states rather than silent empty screens.

There is **no Roblox login**, no user credentials, and no write endpoint usage.
Only anonymous public read requests are made.

---

## Troubleshooting

**"Username not found" for a real account**
Check spelling, or use a display name in the search field. Some accounts are
moderated or renamed; the search fallback shows close matches.

**Avatar or thumbnail stays as a placeholder**
Roblox thumbnails can lag or fail for new avatars. Pull to refresh or reopen
the profile. Clearing the image cache in Settings forces a reload.

**The 3D avatar looks blocky or generic**
That is expected. Public Roblox APIs expose body colors, scales, and asset
metadata but not the avatar mesh or clothing textures, so Blox rebuilds the
body locally and tints it from catalog artwork. Item names and types in the
"Wearing" list are always the real public data.

**Friends list is empty**
Expected for most profiles: friend lists are private without authentication.
Configure a proxy only if you understand the privacy implications.

**Signing fails**
Set a team in Signing & Capabilities or pass `--team`. Free teams expire after
seven days and cannot use certain capabilities; Blox needs none.

**Fonts look like system text**
Confirm the six font files are listed under Info.plist → `UIAppFonts` and are
included in **Copy Bundle Resources**. The checked-in project already does
this.

---

## Data and attribution

- Local data lives only in the app container and can be exported/imported as
  JSON from Settings.
- No analytics, tracking, ads, or third-party SDKs.
- Roblox, Robux, and related marks belong to Roblox Corporation. Builder fonts
  originate from the Roblox client and are included for visual parity with the
  original project.
