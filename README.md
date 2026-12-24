<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/branding/ethamail-wordmark-light.svg">
    <img alt="EthaMail" src="docs/branding/ethamail-wordmark-dark.svg" width="330">
  </picture>
</p>

<p align="center">
  A clean, bring-your-own-mailbox email client for the web, Linux desktop and Android, built in Flutter.
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue"></a>
  <img alt="Platforms: Web, Linux, Android" src="https://img.shields.io/badge/platform-Web%20%7C%20Linux%20%7C%20Android-black">
  <img alt="Flutter 3.44" src="https://img.shields.io/badge/Flutter-3.44-02569B">
  <img alt="Node 20+" src="https://img.shields.io/badge/Node-20%2B-339933">
  <img alt="IMAP and SMTP" src="https://img.shields.io/badge/mail-IMAP%20%2B%20SMTP-22C3A6">
</p>

<p align="center">
  <img src="docs/screenshots/01-inbox.jpg" alt="EthaMail inbox with a newsletter open" width="100%">
</p>

## Your mailbox, a better place to read it

You already have email. EthaMail doesn't ask you to move it anywhere. Point it
at any IMAP and SMTP account (Gmail, Proton through Bridge, Outlook, iCloud,
Fastmail or your own server) and it gets to work. There's no EthaMail account
and no hosted service: you run the small server, and every app talks to it.

Add all your accounts and read them one at a time, or together in one combined
inbox. Newsletters blend into your theme instead of glaring white, senders show
their company logo, and the whole thing looks and works the same in a browser,
on your Linux desktop and on your phone.

## Screenshots

| | |
|---|---|
| ![Reading](docs/screenshots/02-reading.jpg) | ![Compose](docs/screenshots/03-compose.jpg) |
| **Reading**: folders, your list and the open message side by side | **Compose**: a floating window you can minimise while you keep reading |
| ![Accounts](docs/screenshots/04-accounts.jpg) | ![All inboxes](docs/screenshots/05-all-inboxes.jpg) |
| **Accounts**: switch accounts, add another, manage your name and picture | **All inboxes**: every account in one list, each message tagged with where it arrived |
| ![Settings](docs/screenshots/06-settings.jpg) | ![Paper theme](docs/screenshots/07-paper-rail.jpg) |
| **Settings**: ten themes, reading pane, density, composer and more | **Paper theme**: with the folder sidebar folded into an icon rail |
| ![Sign in](docs/screenshots/09-sign-in.jpg) | |
| **Sign in**: pick your provider and the servers fill themselves in | |

<p align="center">
  <img src="docs/screenshots/10-mobile-inbox.jpg" alt="Inbox on Android" width="30%">
  &nbsp;
  <img src="docs/screenshots/11-mobile-drawer.jpg" alt="Folder drawer on Android" width="30%">
  &nbsp;
  <img src="docs/screenshots/12-mobile-message.jpg" alt="Reading a message on Android" width="30%">
</p>
<p align="center"><b>On your phone</b>: the same mail, laid out for one hand</p>

## Everything you need, nothing you don't

**Any mailbox, every mailbox**<br>
Add as many accounts as you like. Switch between them from your picture, or
open All inboxes to read them together. Replies go out from the account the
message arrived in, and you can pick the sender for anything new.

**Reading comes first**<br>
Open messages to the right of your inbox, below it, or full window. Choose
comfortable or compact rows. Collapse the folders into a slim icon rail when
you want more room.

**Email that matches your theme**<br>
HTML newsletters lose their white page and sit on your theme's own background,
dark text is lightened so it stays readable, and coloured buttons keep their
colour. Wide emails shrink to fit your phone. Prefer the original design? Turn
blending off.

**Logos you recognise**<br>
Messages from companies show their logo; people show their initials. Logos are
fetched by your EthaMail server from the sender's own website, so no
third-party logo service learns who emails you.

**Ten themes**<br>
Kelp, Carbon, Midnight, Ocean, Ember, Plum, Kelp light, Paper, Sky and Sand.
Sync with your system's light or dark mode, and let the logo take on each
theme's colour or keep it teal.

**Make it yours**<br>
Set your name (it's used on mail you send), add a profile picture, set a
storage limit for the usage bar under your folders, and change any account's
IMAP and SMTP servers without signing out.

**Safe with untrusted mail**<br>
Email is shown in a sandbox with scripts blocked, and links open outside the
app. The server only ever fetches logos from public internet addresses, so a
crafted email can't use it to reach your home network.

**Fast**<br>
Each account keeps one signed-in connection to its mail server instead of
logging in for every click, and messages you've opened stay cached.

## How it works

One small server does all the mail work. The apps never talk to your mail
server directly: they talk to EthaMail's server over a simple JSON API, and it
speaks IMAP and SMTP for them.

| Part | What it is | Code |
|---|---|---|
| Server | Node, Fastify, imapflow and nodemailer. Holds each signed-in session in memory and serves the web app | `server/` |
| App | One Flutter codebase for the web, Android and iOS | `app/` |
| Desktop | A Tauri window around the web app, with its own title bar controls | `desktop/` |
| Sender logos | Fetched and cached by the server from each sender's website | `server/src/logos.ts` |
| Storage usage | IMAP QUOTA, or a count of message sizes when the server has no quota | `server/src/imap.ts` |

Your accounts are remembered on each device (in the platform keystore on
Android and iOS), so the apps sign themselves back in after the server
restarts. The server itself keeps nothing on disk.

## Project structure

```
server/                 Node + Fastify API: IMAP (imapflow), SMTP (nodemailer), logos
app/
  lib/
    main.dart           Startup: restores every saved account
    accounts.dart       Accounts, profiles and the combined inbox
    mail_controller.dart  Folders and messages across one or many accounts
    screens/            Sign in, mail, message, compose, settings, account
    widgets/            Folder list, message list, email view, avatars, logo
  android/ ios/ web/    Platform shells
desktop/                Tauri wrapper for Linux (deb, rpm, AppImage)
web/                    The original React client, kept for reference
docs/                   README screenshots and branding
```

## Getting started

### Requirements

- Node **20** or later for the server
- Flutter **3.44** (Dart 3.12) to build the apps
- For Android: the Android SDK and JDK 17 or later
- For the desktop app: Rust and the Tauri prerequisites for Linux (WebKitGTK 4.1)

### Run with Docker

```bash
git clone https://github.com/Aerastrata/EthaMail.git
cd EthaMail
docker compose up -d --build
```

The image builds the web app and the server together and serves both on port
4000. Open `http://localhost:4000` and sign in. To publish it somewhere else,
set `ETHAMAIL_PORT` in a `.env` file, for example `ETHAMAIL_PORT=127.0.0.1:4000`
to keep it behind a reverse proxy on the same machine.

> [!IMPORTANT]
> Put the server behind HTTPS before using it from anywhere but your own
> machine. Your mail password passes through it when you sign in.

### Run from source

```bash
npm install
npm run build    # builds the server and the Flutter web app
npm start        # serves everything on :4000
```

For development, run the server and the Flutter app with hot reload in two
terminals:

```bash
npm run dev:server
npm run dev:app    # http://localhost:5173, talking to the server on :4000
```

### Android

```bash
cd app
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

On first launch, enter your EthaMail server's address, then sign in. For your
own builds, change the address the field starts with in
`app/lib/screens/connect_screen.dart` (and `DEFAULT_SERVER` in
`desktop/src/index.html` for the desktop app).

`adb install -r` updates in place, so you stay signed in. Release builds use
the debug key unless you add `android/key.properties` and a keystore. Keep the
same key if you want updates to install over each other. Both are gitignored.

### Linux desktop

```bash
npm run desktop:build
```

That builds `.deb`, `.rpm` and AppImage packages in
`desktop/src-tauri/target/release/bundle/`. The desktop app opens your
EthaMail server's web app in its own window. Set the server address on its
start screen.

### Signing in

Pick your provider and the IMAP and SMTP servers fill themselves in, or open
**Server settings** to enter them. Gmail, iCloud, Yahoo and Fastmail need an
app password. Proton Mail needs Proton Mail Bridge running.

## API

Every app uses the same endpoints. Everything except `connect` and `health`
needs the session token as `Authorization: Bearer <token>`.

| Method | Path | Does |
|---|---|---|
| `POST` | `/api/connect` | Sign in with IMAP and SMTP details, get a session token |
| `POST` | `/api/logout` | End the session |
| `GET` | `/api/mailboxes` | Folders, with their roles (inbox, sent, trash…) |
| `GET` | `/api/messages?mailbox=&page=` | A page of messages, newest first |
| `GET` | `/api/search?mailbox=&q=` | Search a folder |
| `GET` | `/api/messages/:uid?mailbox=` | One message, with its HTML, text and attachment list |
| `GET` | `/api/messages/:uid/attachments/:index` | Download an attachment |
| `POST` | `/api/messages/:uid/flag` | Read, unread, starred |
| `POST` | `/api/messages/:uid/move` | Archive, delete, move |
| `POST` | `/api/send` | Send, with replies threaded and attachments |
| `GET` | `/api/usage` | Storage used |
| `GET` | `/api/logo?domain=` | A sender's company logo, or 204 |
| `GET` | `/api/health` | Health check |

## Development

```bash
cd app && flutter analyze
cd server && npx tsc --noEmit
```

The app lays itself out by width: under 760 px it's the phone layout with a
folder drawer, from 900 px the reading pane can sit beside or below the list.
On the web, HTML email is shown in a sandboxed iframe, and on Android and iOS
in a WebView with the email's own scripts stripped and blocked.

## Credits

Built with [Flutter](https://flutter.dev), [Fastify](https://fastify.dev),
[imapflow](https://imapflow.com), [nodemailer](https://nodemailer.com),
[mailparser](https://nodemailer.com/extras/mailparser/) and
[Tauri](https://tauri.app). Screenshots show made-up people and companies.

## License

EthaMail is released under the [MIT License](LICENSE).
