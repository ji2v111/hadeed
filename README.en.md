<div align="center">

# Hadeed · حديد

**A strength training log for iPhone and the web. Arabic and English, dark and light, and it works fully offline.**

**[Open the web app](https://hadeed-6v5.pages.dev)** · [Download for iPhone](https://github.com/ji2v111/hadeed/releases/latest) · [العربية](README.md)

<img src="docs/moves.webp" width="820" alt="One person performing ten different exercises, with the working muscles coloured">

</div>

## At a glance

- **911 exercises**, all shown by the same realistic person in gym clothes, with the working muscles lit up through the fabric
- **A native iPhone app** in SwiftUI, and **a complete web app** you can install (PWA) with the same design and movements
- **No account, no ads.** Your data stays on your device
- **A Claude connector** (optional) on your own server: Claude can read your workouts and build routines

## iPhone

<table>
<tr><td><img src="docs/ios/en-dark-home.webp" alt="Home"></td><td><img src="docs/ios/en-dark-live.webp" alt="Live workout"></td><td><img src="docs/ios/en-dark-exercise.webp" alt="Exercise page"></td><td><img src="docs/ios/en-dark-stats.webp" alt="Statistics"></td></tr>
<tr align="center"><td>Home</td><td>Logging a workout</td><td>Exercise page</td><td>Statistics</td></tr>
<tr><td><img src="docs/ios/en-light-home.webp" alt="Home in light mode"></td><td><img src="docs/ios/en-light-plates.webp" alt="Plate calculator"></td><td><img src="docs/ios/en-light-calendar.webp" alt="Calendar"></td><td><img src="docs/ios/en-light-month.webp" alt="Monthly report"></td></tr>
<tr align="center"><td>Light mode</td><td>Plate calculator</td><td>Calendar</td><td>Monthly report</td></tr>
</table>

Pictures are from the real app on an iPhone simulator, with made-up data

## Web

<img src="docs/web/wide.webp" alt="The web app on a computer">

Open it once and it keeps working with no signal in any modern browser. The exercise movements (about 100 MB) are saved quietly in the background; you can pause that in Settings

## Features

| | |
|---|---|
| **Logging** | Weight, reps, time, distance, RPE, warm-up, drop and failure sets, supersets, pinned notes, your previous values next to every set |
| **Tools** | Rest timer per exercise, stopwatch, plate calculator, warm-up calculator, live record alerts |
| **Routines** | Folders, drag to reorder, rep ranges, ready programs, and a Trainer that builds a program for you with fixed rules |
| **Progress** | Records, 1RM, a chart for every exercise, body map, muscle distribution, monthly and yearly reports, calendar |
| **Measurements** | Weight, body fat, circumferences, and private progress photos with comparison |
| **Your data** | Import from Hevy and Strong, CSV export, delete everything |

## Internet and sync

The badge at the top always shows whether there is internet. Tap it to see whether everything is synced, how many changes are waiting and when the last sync was, with a **Sync now** button

Everything is saved on the device first. With your own server linked, changes upload by themselves when the signal returns. Link the iPhone and the web app to the same server to see the same workouts on both

## Claude connector

**Settings → Advanced settings → Claude connector.** 11 tools: training summary, workouts, exercise history, records, muscle sets, measurements, and routines (read, add, edit)

```mermaid
flowchart LR
  A["📱 iPhone"] <--> S["Cloudflare Worker<br/>D1"]
  B["🌐 Web<br/>Cloudflare Pages"] <--> S
  S <--> C["Claude"]
```

Photos, videos and private workouts never leave your device. Sign-in uses OAuth with a key you choose, and you can refuse write access when connecting

## Install

**iPhone (free Apple ID, Windows PC)**

1. Download `Hadeed.ipa` from the [latest release](../../releases/latest)
2. Install [AltStore Classic](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) on the iPhone
3. In AltStore: My Apps, **+**, choose `Hadeed.ipa`

Apps signed with a free Apple ID last 7 days. AltStore renews them in the background while AltServer runs on a computer on the same Wi-Fi, or press **Refresh All**

**Web app (Cloudflare Pages)**

In the Cloudflare dashboard create a Pages project from this repository: root directory `web`, build command `npm run build`, output directory `dist`

**Connector and sync (Cloudflare Worker, optional)**

1. Create a Worker from the same repository, named `hadeed`: root directory `server`, no build command, deploy command `npx wrangler deploy`
2. If the deploy stops because the token has no D1 permission, add **D1: Edit** to the build token (My Profile, API Tokens) and retry
3. In the Worker: Settings, Variables and Secrets, add a secret named `APP_KEY` with 20 characters or more
4. In the app: Settings, Advanced settings, Claude connector. Enter the Worker address and the key. In Claude add a custom connector with the same address followed by `/mcp`

## Development

| Folder | |
|---|---|
| `App/` | SwiftUI app (iOS 18+). `Core/` is plain Swift and runs its tests anywhere: `swift test` |
| `web/` | React + Vite PWA, published on Cloudflare Pages. `npm test`, `npm run build` |
| `server/` | Cloudflare Worker: sync, OAuth and the MCP connector. `npm test` runs the real Worker locally |
| `figure/` | Draws the person and every movement |

## Credits

Exercise list based on [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (public domain). The body, clothes and hair come from [MakeHuman](https://github.com/makehumancommunity/makehuman) (CC0); movements and equipment are ours, drawn with [Blender](https://www.blender.org). Fonts: Readex Pro and Barlow Condensed (OFL). Web icons: Lucide (ISC). An independent project, not affiliated with Hevy or Strong
