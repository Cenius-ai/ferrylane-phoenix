# Ferrylane — complete Elixir/Phoenix monitoring dashboard example app

**Ferrylane** is Apache-2.0-licensed and fully open-source: a monitoring dashboard written in Elixir/Phoenix that you can run, modify, and ship commercially without restrictions. Ferrylane is a Phoenix (Elixir) + LiveView full-stack web app that shows a live ferry departure board for each harbour, the passenger capacity of the vessel on every crossing, and pushes delay notices to subscribed co…. Grab Ferrylane from this repo and self-host it, or [remix it on cenius.ai](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix) — the platform grants full rebrand rights on every change.


[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE) ![Stack](https://img.shields.io/badge/Stack-Elixir%2FPhoenix-3b82f6) [![Built with cenius.ai](https://img.shields.io/badge/Built%20with-cenius.ai-8b5cf6)](https://cenius.ai)

[![Open in cenius.ai](https://img.shields.io/badge/▶%20Open%20%26%20edit%20in-cenius.ai-8b5cf6?style=for-the-badge)](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix)

> **▶ [Open & edit in cenius.ai](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix)** — one click to an editable workspace: describe changes in plain English, get an instant preview, one-click deploy and host. Modifications made on the platform come with full rebrand & relicense rights.

_Local clone? See [Quick start](#quick-start) below. cenius.ai is the zero-setup path._

## Demo

![Ferrylane — monitoring dashboard](.github/media/poster.png)

![Ferrylane demo — monitoring dashboard built with Elixir/Phoenix](.github/media/hero_flagship.gif)

📽 **[Demo video on cenius.ai](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix)** — the complete run-through · [MP4](.github/media/demo.mp4)

## Screenshots

<img src=".github/media/shot-1.png" width="32%" alt="Ferrylane monitoring dashboard screenshot 1"/> <img src=".github/media/shot-2.png" width="32%" alt="Ferrylane monitoring dashboard screenshot 2"/> <img src=".github/media/shot-3.png" width="32%" alt="Ferrylane monitoring dashboard screenshot 3"/>

## Quick start

```bash
./install.sh   # installs dependencies + seeds demo data
```

See [`INSTALL.md`](INSTALL.md) for full setup and usage instructions.

## Usage guide

Everything below is reachable in the running app. Sign in as
`cenius@cenius.ai` / `cenius` for the full admin experience, or as
`mara.olsson@example.com` / `commuter-mara` for the commuter view.

### 1. Operations dashboard (`/dashboard`)

The shift view for harbour operations, linked from the header on every screen:

- today's totals: crossings, still to sail, seats taken out of the day's total
  passenger spaces, average load (with its state in words) and how many commuter
  subscriptions are in place;
- **Load by harbour** — the load carried by each harbour today as a bar, with
  its crossing count, what is still to sail and its next departure;
- **Departures by hour** — the shape of the day, every crossing counted in its
  harbour's local time;
- **Next crossings across the network** — the next twelve departures from any
  harbour, soonest first, each linking to its crossing page and board;
- **Dispatch board** — the delay notices currently in force.

Leave it open while you change a crossing or publish a notice as an admin: the
figures move without a reload.

### 2. The network overview (`/`)

The front door: today's totals across the network (crossings, still to sail,
passengers aboard, active notices), a card per harbour with its next three
crossings and their capacity bars, and the latest delay notices. It refreshes
live — leave it open in a second tab while you change something as an admin.

### 3. A harbour board (`/h/HRB`)

Pick a harbour from the switcher, or open one from the overview.

_Full guide: [`USAGE.md`](USAGE.md)_

## Features

- Email/password accounts and session auth
- Live departure board per harbour
- Vessel capacity per crossing
- Delay notices pushed to subscribed commuters
- Commuter harbour subscriptions
- Admin CRUD on the sailing timetable
- Admin CRUD on delay notices
- Seeded demo data so the app demonstrates immediately
- Clean-minimal visual polish pass
- Automated verification

## Architecture

Everything runs out of the box: a Elixir/Phoenix codebase (86 files). `install.sh` provisions dependencies and seeds demo data so the app starts with something real to explore. Top-level layout: `config/`, `lib/`, `priv/`, `scripts/`, `test/`. Full setup details: [`INSTALL.md`](INSTALL.md).

## FAQ

### How do I self-host Ferrylane?

`git clone` + `./install.sh` gets you a running instance — the install script provisions dependencies and demo data. Full steps live in [`INSTALL.md`](INSTALL.md); nothing external is needed to try it.

### Which framework or language does Ferrylane use?

Powered by Elixir/Phoenix. This repo is the real thing — full source, seed data, and all — ready to clone and start up. Highlights include admin CRUD on the sailing timetable.

### How do I customise Ferrylane's branding?

White-labeling is supported: fork the MIT-licensed source and rebrand it yourself, or use [cenius.ai](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix) to make changes in a guided workspace — platform modifications come with full rebrand rights.

### What license does Ferrylane use?

The code is under the Apache-2.0 license, which allows commercial use without restriction. You can build, sell, and deploy it freely. Full text: [LICENSE](LICENSE).

### How can I customize Ferrylane without editing code?

Describe what you want changed on [cenius.ai](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix) — no code editing needed; the platform produces a fresh build you can download and deploy.

## License & rebranding

Released under the [Apache License 2.0](LICENSE) (© 2026 Cenius AI) — free for personal and commercial use. The Cenius name/logo are trademarks (see NOTICE).

**Need a customized version?** [Remix this app on cenius.ai](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix) — modifications made on the platform come with **full rebrand & relicense rights** over your derivative.

## Built with cenius.ai

This entire application — code, design, seeded demo data — was generated on **[cenius.ai](https://cenius.ai)** from a plain-English description.

- 🚀 [Build your own app on cenius.ai](https://cenius.ai)
- 🎛️ [Remix Ferrylane on the marketplace](https://cenius.ai/marketplace/p/ferrylane?ref=gh&utm_campaign=ferrylane-phoenix) — open it in a workspace, prompt for changes, and ship your own version.

More open-source apps: [the Cenius-ai catalog](https://github.com/Cenius-ai) · [showcase index](https://github.com/Cenius-ai/showcase)
