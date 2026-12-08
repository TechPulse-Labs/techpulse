<div align="center">

<img src="docs/icon.png" width="96" alt="TechPulse app icon">

# TechPulse

**Technology news from global sources, explained in Turkish.**

An Android app that follows AI, cybersecurity, software, mobile, hardware, cloud, data and game development news, and turns each story into a short Turkish summary with a deeper technical read underneath.

[**Download the APK**](https://github.com/TechPulse-Labs/techpulse/releases/latest) · [Kurulum rehberi (Türkçe)](docs/KURULUM.md) · [How it works](#how-it-works) · [Build from source](#building-from-source)

[![App build](https://github.com/TechPulse-Labs/techpulse/actions/workflows/app.yml/badge.svg)](https://github.com/TechPulse-Labs/techpulse/actions/workflows/app.yml)
[![Data pipeline](https://github.com/TechPulse-Labs/techpulse/actions/workflows/data.yml/badge.svg)](https://github.com/TechPulse-Labs/techpulse/actions/workflows/data.yml)

<br>

<img src="docs/screenshots/hero.webp" width="860" alt="TechPulse feed, article and Explore screens">

</div>

## Why TechPulse

Most of what matters in technology is published in English, spread across company blogs, security advisories, research feeds and news sites. Keeping up means checking dozens of places and reading long articles in a second language.

TechPulse does that reading for you. Every hour it collects new stories from more than 180 publisher feeds and from sources such as Hacker News, Hugging Face, GitHub, NVD and CISA, writes an original Turkish summary of each one, and delivers it to your phone. Every story links back to its publisher, so you can always go to the original.

The app is built for software developers, engineering students and anyone curious about technology who prefers to read in Turkish. **The app's interface and content are in Turkish.**

## Download and install

TechPulse is distributed as an APK through GitHub Releases. It is not on Google Play.

1. On your Android phone, open the [latest release](https://github.com/TechPulse-Labs/techpulse/releases/latest).
2. Under **Assets**, download **`TechPulse.apk`** (about 22 MB).
3. Open the downloaded file. If Android asks for permission to install apps from this source, allow it for your browser or file manager.
4. Tap **Install**. Google Play Protect may warn you because the app does not come from the Play Store; choose **Install anyway**.
5. Open TechPulse, pick the topics you want to follow, and you are ready.

New versions install over the old one, and your saved articles and notes are kept. On older 32‑bit phones, use **`TechPulse-32bit.apk`** from the same page.

A step-by-step guide in Turkish, including troubleshooting, is in [docs/KURULUM.md](docs/KURULUM.md).

## Features

### A feed shaped by your interests

- Choose from eight areas on first launch: AI, Cybersecurity, Web & Software, Mobile Development, Embedded & Hardware, Cloud & DevOps, Data Science, and Game Development.
- **Sizin İçin** (For You) shows only your areas; **Tümü** (All) shows everything as it is published.
- Filter by time (last hour to last year) and sort by recommended, newest or oldest. The recommended order weighs importance, community interest and recency.
- Pull to refresh, or tap the logo to jump back to the top.

### Articles you can read at two depths

- Each story opens with a framed **summary** and a short **background** section explaining why it happened.
- Switch between **Temel** (plain-language) and **Teknik** (engineering detail) reading modes with one tap.
- Technical terms in the text are tappable. A **glossary card** explains the term, gives its Turkish equivalent and describes what it is used for in practice. A built-in dictionary covers common terms such as TLS, API and ML‑KEM even when the story itself does not mark them.
- A reading progress bar, related stories at the end, and an option to show the original English headline.

### Explore and area pages

- **Search** across everything in the app: news, articles, models, papers, vulnerabilities, software releases, datasets, games, cloud outages and OWASP risks.
- **Bu Hafta Ne Değişti?** (What changed this week?) summarizes the past seven days for your areas.
- Popular stories and trending topics.
- Each area has its own page with six subtopics and live data panels, for example:
  - **AI:** trending Hugging Face models and the day's most discussed research papers
  - **Cybersecurity:** new CVEs from NVD with an adjustable CVSS threshold, CISA's Known Exploited Vulnerabilities list, and every edition of the OWASP Top 10 from 2003 to 2025
  - **Cloud & DevOps:** recent incidents from the status pages of major cloud providers
  - **Game Development:** Steam's top sellers and most played games
  - Latest stable versions of the languages, frameworks and tools each subtopic follows

### Saved articles and study notes

- Save any story; saved stories stay readable offline.
- Add a personal note of up to 100 words to a story, or attach notes to individual paragraphs while you read.
- Search saved stories by title and note text, filter them, and swipe to remove.
- Export your saved stories as a JSON backup (to move to a new phone) or as a readable PDF of your notes, and restore from a backup file.

### Notifications and sharing

- New stories in your areas arrive as phone notifications. The app checks for updates in the background about every 30 minutes, and you can turn this off in Android settings.
- Share a story directly to WhatsApp, Instagram, SMS or Telegram. The shared link opens the story in TechPulse if the recipient has the app, and otherwise shows a web page with the summary and a download button.

### Personalization and privacy

- Light, dark or system theme, three text sizes, and an optional display name for the greeting.
- **No account and no tracking.** Your interests, saved stories, notes and reading history are stored only on your phone. The app contains no API keys and sends nothing about you to a server.
- You can see how much storage the app uses and delete all local data from Settings.

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/onboarding.webp" width="200" alt="Welcome screen"><br><sub>Welcome</sub></td>
    <td align="center"><img src="docs/screenshots/feed.webp" width="200" alt="Feed"><br><sub>Feed</sub></td>
    <td align="center"><img src="docs/screenshots/article.webp" width="200" alt="Article with summary"><br><sub>Article</sub></td>
    <td align="center"><img src="docs/screenshots/glossary.webp" width="200" alt="Glossary card"><br><sub>Glossary card</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/explore.webp" width="200" alt="Explore"><br><sub>Explore and weekly summary</sub></td>
    <td align="center"><img src="docs/screenshots/search.webp" width="200" alt="Search results"><br><sub>Search</sub></td>
    <td align="center"><img src="docs/screenshots/models.webp" width="200" alt="Trending AI models"><br><sub>AI models</sub></td>
    <td align="center"><img src="docs/screenshots/security.webp" width="200" alt="New vulnerabilities with CVSS filter"><br><sub>Vulnerabilities</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/owasp.webp" width="200" alt="OWASP Top 10"><br><sub>OWASP Top 10</sub></td>
    <td align="center"><img src="docs/screenshots/saved-note.webp" width="200" alt="Adding a study note"><br><sub>Study notes</sub></td>
    <td align="center"><img src="docs/screenshots/share.webp" width="200" alt="Share sheet"><br><sub>Sharing</sub></td>
    <td align="center"><img src="docs/screenshots/backup.webp" width="200" alt="Storage and backup"><br><sub>Backup</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/dark-feed.webp" width="200" alt="Feed in dark theme"><br><sub>Dark theme</sub></td>
    <td align="center"><img src="docs/screenshots/dark-article.webp" width="200" alt="Article in dark theme"><br><sub>Summary and background</sub></td>
    <td align="center"><img src="docs/screenshots/dark-security.webp" width="200" alt="Cybersecurity page in dark theme"><br><sub>Cybersecurity</sub></td>
    <td align="center"><img src="docs/screenshots/dark-settings.webp" width="200" alt="Settings in dark theme"><br><sub>Settings</sub></td>
  </tr>
</table>

<sub>Screenshots are generated by the test suite on every build, so they always match the current version of the app.</sub>

## How it works

TechPulse has no backend server. A scheduled pipeline on GitHub Actions prepares the content, publishes it as static JSON on GitHub Pages, and the app reads those files.

```
Publisher feeds (RSS/Atom), Hacker News, Hugging Face, GitHub, NVD, CISA KEV,
Steam, cloud status pages, endoflife.date
        │  every hour
        ▼
Data pipeline · GitHub Actions · Node.js + TypeScript  (pipeline/)
  collect → clean → deduplicate → classify into areas → read the source page
  → AI editor writes the Turkish headline, summary and detailed text
  → validate against the schema → keep a 21-day archive
        │
        ▼
GitHub Pages · static JSON API  (v1/news.json, cves.json, releases.json, weekly.json, …)
  plus share pages at /h/<id> with Open Graph previews
        │  HTTPS
        ▼
Flutter app  (app/)
  cache first, then network · works offline · personal data in on-device SQLite
```

**The AI editor.** For each new story the pipeline reads the publisher's page and asks a language model for a structured response: a Turkish headline, a summary, plain and technical versions of the text, background, and glossary terms. It uses Google Gemini or Anthropic Claude, depending on which API key is configured as a repository secret. If no key is available, it falls back to the open-source OPUS‑MT translation model so the feed keeps working. Each story is written once and reused in later runs, and anything that fails validation never reaches the app.

**Reliability.** Every source is fetched independently, so one broken feed does not stop the others. If the AI editor cannot write a story, it is published with its short summary and retried in the next hourly run. On the phone, the last downloaded data stays available when there is no connection.

**Copyright.** TechPulse does not republish articles. It writes its own summary, always names the publisher, and links to the original story.

**App links.** The companion repository [TechPulse-Labs/techpulse-labs.github.io](https://github.com/TechPulse-Labs/techpulse-labs.github.io) hosts the Android `assetlinks.json` file, which lets shared `techpulse-labs.github.io/techpulse/h/…` links open directly in the app.

## Tech stack

| Layer | Technologies |
|---|---|
| Mobile app | Flutter 3.47, Dart, Riverpod 3 (state), dio (networking), sqflite (local database), shared_preferences, cached_network_image |
| Device features | WorkManager (background checks), flutter_local_notifications, Android App Links, `pdf` and `file_picker` (backup) |
| Design | Custom design system with light and dark palettes; Inter, Newsreader and JetBrains Mono typefaces; custom line icons |
| Data pipeline | Node.js 24, TypeScript, Mozilla Readability, fast-xml-parser, linkedom |
| AI and translation | Google Gemini or Anthropic Claude (structured output), OPUS‑MT fallback (Python, Hugging Face Transformers) |
| Hosting and CI | GitHub Actions (hourly pipeline, build, tests, emulator smoke test, release), GitHub Pages (JSON API) |

## Project structure

```
app/                  Flutter application
  lib/
    core/             theme, areas, glossary, config, formatting
    data/             models, repository (cache then network), SQLite store, backup
    state/            Riverpod providers, feed ranking, search
    ui/               screens: home, detail, explore, saved, settings, onboarding
    background/       background update checks and notifications
  test/               unit and widget tests, screenshot tests
pipeline/             data pipeline
  src/sources/        one module per source type (RSS, Hacker News, Hugging Face, GitHub, NVD, …)
  src/                classification, AI editor, validation, weekly summary, share pages
  mt/                 OPUS-MT translation fallback (Python)
  test/
tools/                platform setup, emulator smoke test, CI helpers
docs/                 installation guide (Turkish) and screenshots
.github/workflows/    data.yml (hourly data), app.yml (build and release), sources-check.yml
```

## Building from source

### Requirements

- Flutter 3.47 (stable) and Android SDK, with Java 17
- Node.js 22.18 or newer for the pipeline (CI uses Node.js 24)

### Run the app

```bash
cd app
flutter pub get
flutter run
```

The app reads the public data feed at `https://techpulse-labs.github.io/techpulse/v1/` by default. To point it at your own deployment of the pipeline:

```bash
flutter run --dart-define=API_BASE_URL=https://<your-user>.github.io/<repo>/v1/
```

Build a release APK split per architecture, as CI does:

```bash
flutter build apk --release --split-per-abi
```

### Run the pipeline locally

```bash
cd pipeline
npm ci
npm test
MT_DISABLED=1 OUT_DIR=dist npm start
```

Without an API key the pipeline still collects and publishes data, with original English text. Set `GEMINI_API_KEY` or `ANTHROPIC_API_KEY` to enable the AI editor; the full list of environment variables is documented at the top of [`pipeline/src/index.ts`](pipeline/src/index.ts).

### Tests

```bash
cd app && flutter analyze && flutter test --exclude-tags screenshots
cd pipeline && npm test && npm run typecheck
```

Every push to `main` runs static analysis and the full test suite, renders the screenshots in both themes, builds the APKs, installs the release build on an Android emulator to walk through the main screens and check for crashes, and only then publishes it to [Releases](https://github.com/TechPulse-Labs/techpulse/releases/latest).

## Team

TechPulse was built as the term project for the **Mobile Application Programming** (Mobil Uygulama Programlama) course at **Istanbul Beykent University**.

- **Esma Nur Yıldızhan** · [@esmanuryildizhan](https://github.com/esmanuryildizhan)
- **Zeynep Yaren Dalgıç** · [@ZeynepYarend](https://github.com/ZeynepYarend)

Course instructor: Fuat Candan

## License

<!-- TODO: choose a license (for example MIT) and add a LICENSE file before making the project public. -->
License to be announced. News content belongs to its original publishers; TechPulse only links to and summarizes it. Fonts are included under the SIL Open Font License (see `app/assets/fonts/`).
