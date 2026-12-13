<p align="center">
  <img src="docs/icon.png" alt="Paperless for Mac app icon" width="128">
</p>

# Paperless for Mac

A native macOS client for [Paperless-ngx](https://docs.paperless-ngx.com/).
Search your documents as you type, read them in a built-in preview and add new
ones by drag and drop. All of it runs through your server's REST API.

It is written in SwiftUI and has no third-party dependencies. It runs on
Apple silicon and Intel Macs with **macOS 15 Sequoia or newer**.

> **Languages:** the app speaks **English and German**. Pick the language on
> the sign-in screen when you first start it, and change it any time in the
> settings.

> **Unofficial:** this is an independent project and is not affiliated with
> the Paperless-ngx team.

<p align="center">
  <img src="docs/screenshots/search.png" alt="Search for 'invoice' with highlighted matches in the result list and in the PDF preview" width="900">
</p>

---

## Contents

- [Features](#features)
- [Installation](#installation)
- [Signing in](#signing-in)
- [Searching](#searching)
- [Viewing documents](#viewing-documents)
- [Adding documents](#adding-documents)
- [App lock](#app-lock)
- [Language](#language)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Building it yourself](#building-it-yourself)
- [Privacy and security](#privacy-and-security)
- [Troubleshooting](#troubleshooting)
- [Project layout](#project-layout)
- [License](#license)

---

## Features

| | |
|---|---|
| **Search as you type** | Results appear while you type. Partial words match too, so `invo` finds `invoice`. |
| **Highlighted matches** | Each result shows a snippet with the search terms in bold, and the PDF preview marks every hit and jumps to the first one. |
| **Two search modes** | *Full text* uses the Paperless search index, including syntax such as `tag:taxes` or `"exact phrase"`. *Title & content* matches any substring. |
| **Filters in the sidebar** | Inbox, correspondents, document types and tags, each with its document count. |
| **Built-in preview** | PDFs and images directly in the window, plus a tab with the OCR text and one with all details. |
| **Open, save, share** | Open in your default app, *Save as …*, open in the Paperless web interface, or copy a link. |
| **Add documents** | With `⌘O`, by dropping files on the window or the Dock icon, or with *Open With → Paperless* in Finder. Title, correspondent, document type and tags are optional. |
| **Processing status** | Follows each upload until Paperless has finished processing it, then links to the new document. |
| **App lock** | Optionally ask for a PIN or password every time the app starts. `⌘L` locks it right away. |
| **Global hotkey** | `⌃⌥P` brings the app to the front from anywhere, with the cursor already in the search field. |
| **English and German** | Choose on the sign-in screen or in the settings. The window switches immediately. |
| **Light and dark** | Follows the system appearance. |

## Installation

1. Download `Paperless-x.y.z.zip` from
   [Releases](https://github.com/marvingerstner/paperless-mac/releases/latest)
   and unzip it.
2. Move **Paperless.app** to your *Applications* folder.
3. Open it once from there with **right-click → Open**.

The app is not notarized by Apple, so the first launch shows a warning. If macOS
will not open it at all, go to *System Settings → Privacy & Security*, scroll
down to the message about Paperless and click **Open Anyway**. You only need to
do this once.

Alternatively, remove the quarantine flag in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Paperless.app
```

## Signing in

Enter your server address and sign in with **username and password** or
paste an **API token**. You find the token in the
Paperless web interface under *your username → My Profile → API Auth Token*.

<p align="center">
  <img src="docs/screenshots/login.png" alt="Sign-in screen with the language switch, server address, sign-in method, username and password" width="620">
</p>

With username and password, the app asks the server for a token once and then
discards the password. Only the token is stored, in the macOS keychain.

You can type the address with or without `https://`. A trailing `/api` is
removed automatically.

## Searching

Start typing in the search field at the top right. `↩` selects the first
result, and `↑` / `↓` move through the list.

The sidebar narrows the list to the inbox, a correspondent, a document type or
a tag. These filters combine with the search text. Next to the search mode you
can sort by relevance, date created, date added or title.

<p align="center">
  <img src="docs/screenshots/filter.png" alt="Documents filtered by the tag 'Taxes 2025' with the PDF preview of a tax assessment" width="900">
</p>

## Viewing documents

Every document has three tabs:

- **Preview**: the archived PDF from Paperless, with your search terms
  highlighted.
- **Text**: the OCR text Paperless extracted.
- **Details**: title, correspondent, document type, dates, archive serial
  number, page count, original file name and tags.

<p align="center">
  <img src="docs/screenshots/details.png" alt="Details tab listing the metadata of a document" width="900">
</p>

Double-click a document or press `↩` to open it in your default PDF app. The
context menu also offers the original file, *Save as …*, the web interface and
*Copy link*.

## Adding documents

Drop files onto the window or the Dock icon, press `⌘O`, or use the **+**
button in the toolbar. You can add several files at once.

<p align="center">
  <img src="docs/screenshots/upload.png" alt="Upload dialog for two PDFs with optional correspondent, document type and tags" width="900">
</p>

Anything you leave on *Automatic* is filled in by Paperless
itself, using its matching rules. The dialog follows each file until Paperless
reports that processing has finished, then links to the new document.

The app accepts every file type your Paperless server accepts. It registers
itself for PDF, images, plain text, Word, OpenDocument text and e-mail files,
so they show up under *Open With* in Finder.

## App lock

You can protect the app with a **PIN** (4 to 12 digits) or a **password**
(at least 6 characters). Paperless then asks for it every time it starts and
shows nothing until you enter it.

- Set it up right away on the sign-in screen under *App lock*, or leave it on
  *None*.
- Later you find it in *Settings → App Lock*: set it up, change it or turn it
  off. Changing and turning off need the current PIN or password.
- `⌘L` (*Paperless → Lock Paperless*) locks the app at any time.
- After five wrong entries you have to wait 30 seconds, and the wait doubles
  with each further mistake, up to 15 minutes.
- Forgot it? Click *Forgot your PIN?* on the lock screen. This removes the lock
  and signs you out, so nobody can get past the lock this way. Then sign in
  again.

Only a salted hash of the PIN or password is stored (PBKDF2-SHA256, in the
macOS keychain). The lock keeps other people who use your Mac out of the app.
It is not a replacement for a macOS login password: someone who is signed in to
your macOS user account can still reach the keychain.

## Language

The interface is available in **English** and **German**. On first launch the
app follows your Mac's language; the switch at the top of the sign-in screen
changes it right away. Later you find it in *Settings → Language*.

<p align="center">
  <img src="docs/screenshots/settings.png" alt="Settings window with the interface language picker" width="480">
</p>

Every window updates immediately. The menu bar and the system's open and save
panels follow after a restart, which the settings offer with one click.

<p align="center">
  <img src="docs/screenshots/search-de.png" alt="The same app with the German interface" width="900">
</p>

## Keyboard shortcuts

| Shortcut | Action |
|---|---|
| `⌃⌥P` | Bring the app to the front and focus the search field, from anywhere. Can be turned off in the settings. |
| `⌘F` | Focus the search field |
| `↩` in the search field | Select the first result |
| `↑` / `↓` | Move through the results |
| `↩` or double-click | Open the document in your default app |
| `esc` | Back to the search field |
| `⌘O` | Add documents |
| `⌘R` | Reload |
| `⌘L` | Lock the app (when an app lock is set up) |
| `⌘,` | Settings: language, server, sign out, app lock, default search mode, hotkey |

The interface follows the system's light or dark appearance:

<p align="center">
  <img src="docs/screenshots/search-dark.png" alt="The same search in dark appearance" width="900">
</p>

## Building it yourself

All you need is macOS 15 or newer and Xcode 16 or newer (or the matching Swift
toolchain).

```sh
git clone https://github.com/marvingerstner/paperless-mac.git
cd paperless-mac
./scripts/build-app.sh
```

This produces `build/Paperless.app` as a universal binary for Apple silicon and
Intel, signed ad hoc. Two options:

```sh
./scripts/build-app.sh --install   # also copies the app to /Applications
./scripts/build-app.sh --zip       # also packs build/Paperless-<version>.zip
```

The app icon is rendered from the Paperless-ngx leaf (`Resources/logo_leaf.svg`):

```sh
swift scripts/make-icon.swift
```

### Trying it against a test server

If the environment variables `PAPERLESS_URL` and `PAPERLESS_TOKEN` are set, the
app connects with them. The keychain and the saved settings are left untouched:

```sh
open --env PAPERLESS_URL=https://paperless.example.com \
     --env PAPERLESS_TOKEN=… build/Paperless.app
```

## Privacy and security

- The app talks **only to the server you enter**. There is no analytics, no
  telemetry and no update check.
- The API token is stored in the **macOS keychain**. Your password is never
  stored.
- The optional app lock stores only a salted hash of your PIN or password, also
  in the keychain.
- Previews and thumbnails are cached in memory and in the app's own cache
  folder. Files you open are placed in a temporary folder.
- Use `https://` for any server outside your home network. With `http://`
  the token travels unencrypted.

## Troubleshooting

| Symptom | What to do |
|---|---|
| *"Paperless" cannot be opened* | See [Installation](#installation). The app is not notarized. |
| *Access denied* | Username, password or token is wrong, or the token was regenerated in the web interface. Sign out in the settings and sign in again. |
| Server error 406 at sign-in | Update to 1.0.0 or newer. Earlier builds asked for a fixed API version that newer servers reject. |
| Search finds nothing in *Full text* mode | The Paperless search index may be out of date. Run `document_index reindex` on the server, or switch to *Title & content*. |
| Self-signed certificate is rejected | Add the certificate to your keychain and mark it as trusted, or put a reverse proxy with a valid certificate in front of Paperless. |
| `⌃⌥P` does nothing | Another app already uses this shortcut. Turn the hotkey off in the settings. |

## Project layout

```
Package.swift                     Swift package, one executable target
Resources/
    Info.plist                    Bundle metadata and document types
    en.lproj, de.lproj            Localized bundle strings
    AppIcon.icns, AppIcon-1024.png
    logo_leaf.svg                 Paperless-ngx leaf, source of the icon
scripts/
    build-app.sh                  Builds, signs and optionally zips the .app
    make-icon.swift               Renders the icon set from the SVG
Sources/Paperless/
    PaperlessApp.swift            App entry point, menu commands, Dock and Finder handling
    AppState.swift                Session, metadata and actions (open, save, upload)
    PaperlessAPI.swift            REST client for Paperless-ngx
    Models.swift                  API models and search query building
    SearchModel.swift             Debounced search with paging
    UploadSession.swift           Upload and processing status
    Keychain.swift                Token and app lock storage
    AppLock.swift                 PIN or password lock, hashing, retry delay
    Localization.swift            English and German texts, language switching
    Support.swift                 Thumbnail cache and global hotkey
    ContentView.swift             Three-column main window
    SidebarView.swift             Library, correspondents, document types, tags
    DocumentListView.swift        Result list with snippets and tags
    DocumentDetailView.swift      Preview, text and details tabs
    UploadView.swift              Upload dialog
    LoginView.swift               Sign-in, with optional app lock
    LockView.swift                Lock screen and app lock setup
    SettingsView.swift            Settings window
```

The screenshots show fictitious demo documents.

## License

[MIT](LICENSE). Marvin Gerstner <hello@marvin-gerstner.de>

The app icon uses the leaf logo of [Paperless-ngx](https://github.com/paperless-ngx/paperless-ngx).
The logo belongs to the Paperless-ngx project, is licensed under GPL-3.0 and is
not covered by the MIT license of this repository.
