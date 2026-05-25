<p align="center">
  <img src="assets/images/logo.svg" width="104" alt="An open book with two bookmarks">
</p>

# FicShelf

An unofficial [Archive of Our Own](https://archiveofourown.org/) reader for Android, built with Flutter. Browse by fandom or tag, save works for offline reading, and pick up where you left off.

**[Download the latest Android APK](https://github.com/Jesus-MMM/ficshelf/releases/latest)** · [Build from source](#development) · [Report a bug](https://github.com/Jesus-MMM/ficshelf/issues)

FicShelf is an independent project. It is neither affiliated with nor endorsed by Archive of Our Own or the Organization for Transformative Works.

## Install on Android

1. Open [Releases](https://github.com/Jesus-MMM/ficshelf/releases) and download the `.apk` under **Assets**. The **Source code** archives are for developers.
2. Open the APK on your phone. If Android prompts you, temporarily allow your browser or file manager to install apps from that source.
3. If AO3 asks for confirmation, tap **Confirm AO3 manually** on the Home screen. Review the notices on AO3 and tap **Done** when finished. Some works require an AO3 account.

To verify the download on Linux, save `SHA256SUMS` alongside the APK and run `sha256sum -c SHA256SUMS` in that directory.

> **Coming from a development build?** The GitHub release (`io.github.jesus_mmm.ficshelf`) installs alongside the development app (`com.example.ficshelf`). Each has its own library. Keep your old installation if you need its downloads or reading history. They do not migrate automatically.

## Find your next read

Start with **Search → Fandoms**, choose a media category, and pick a fandom. Tap **Tags** in the results to narrow the list by a relationship, character, or additional tag. You can also start with **Search → Tags** to explore across fandoms.

| Feature | What you can do |
| --- | --- |
| Search | Paste an AO3 work link, look up a title or author, filter by language, length or completion status, and save searches. |
| Library | Organize works on shelves, mark favorites and return to recent chapters. |
| Offline reading | Download originals or translations from a work’s detail page. Pause and resume downloads without fetching saved chapters again. |
| Reader | Adjust typography, line spacing and background, scroll continuously across chapters or listen with your device’s text-to-speech engine. |
| Translation | Choose a provider and target language. The app interface is in English; translation applies to the work’s text. |

## Privacy and limitations

- **AO3 access:** The app loads indexes and works on demand. Site changes, account permissions, outages and request limits can affect results. Complete any verification in the built-in browser.
- **Content:** AO3 hosts mature and explicit works. The reader can request works with `view_adult=true`, so the site’s usual warning may not appear before each work. Check ratings and archive warnings before reading.
- **Local data:** The library, history, chapters and translations are stored on the device. If you sign in, the app remembers your credentials using secure storage. The embedded browser stores session cookies. Your local library does not sync across devices.
- **External services:** Translating a chapter sends its text to your selected provider: Google Translate, DeepL, LibreTranslate or MyMemory. API keys, quotas and fees vary. The Google Translate integration uses an unofficial endpoint and may stop working. The app may download fonts from Google Fonts. Your speech engine may also use online services.
- **Authors’ rights:** Works belong to their respective creators. Respect [AO3’s Terms of Service](https://archiveofourown.org/tos), request limits and authors’ rights.

## Development

Android is the tested platform. The other Flutter platform directories are not a guarantee of support.

Reference toolchain: Flutter 3.50.2 stable, Dart 3.14.2, JDK 17 and Android SDK 36. Run `flutter doctor` to check your setup. Connect an Android phone with USB debugging enabled and replace `DEVICE_ID` with the ID shown by `flutter devices`.

```sh
git clone https://github.com/Jesus-MMM/ficshelf.git
cd ficshelf
flutter pub get
flutter test
flutter analyze --no-fatal-infos
flutter devices
flutter run -d DEVICE_ID
```

For a local test APK, run `flutter build apk --debug`. Distribution builds require a private signing key.

### Signing a distribution build

Gradle reads a PKCS12 keystore from `~/.config/ficshelf/release.p12` (alias `ficshelf`) and its password from `~/.config/ficshelf/signing.properties` (`storePassword=YOUR_PASSWORD`). Use the same password for the key and the keystore. Keep both files private, back them up securely and reuse the same key for updates. Choose your own application ID when distributing a fork.

Run `flutter build apk --release` and verify `build/app/outputs/flutter-apk/app-release.apk` with `apksigner verify --verbose --print-certs`.

### Project layout

- [`lib/presentation`](lib/presentation) — screens, routing and Riverpod state.
- [`lib/domain`](lib/domain) — entities and repository interfaces.
- [`lib/data`](lib/data) — AO3 access, translation providers and local storage with Hive.
- [`packages/ao3`](packages/ao3) — local `ao3_client` module based on `ao3` 0.0.33.
- [`packages/flutter_inappwebview_android`](packages/flutter_inappwebview_android) — vendored Android WebView implementation with build compatibility changes.

## Reporting bugs

[Open an issue](https://github.com/Jesus-MMM/ficshelf/issues) with the app version, Android version, steps to reproduce, and expected and actual results. Remove account details, reading history, cookies, passwords, API keys and private content from screenshots and logs.

## Licensing

FicShelf’s original code is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). You may use, modify and share it for noncommercial purposes. For commercial use outside the license’s permitted purposes, obtain separate permission from the copyright holder.

When sharing any part of the software, including a modified version, give recipients the license text or its [official URL](https://polyformproject.org/licenses/noncommercial/1.0.0) and preserve this attribution:

```text
Required Notice: Copyright 2026 Jesus-MMM — FicShelf (https://github.com/Jesus-MMM/ficshelf)
```

Third-party components retain their own licenses, including the [BSD 3-Clause license for the AO3 client](packages/ao3/LICENSE) and [Apache 2.0 for the Android WebView implementation](packages/flutter_inappwebview_android/LICENSE). This license grants no rights to works hosted on AO3.
