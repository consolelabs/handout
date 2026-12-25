<div align="center">

<img src="docs/brand/share-mark-1024.png" alt="Handout icon" width="112">

# Handout

Send a file, a folder or a running dev server as a link on your own domain, from your own machine.

[![Release](https://img.shields.io/github/v/release/consolelabs/handout?label=release)](https://github.com/consolelabs/handout/releases/latest)
[![CI](https://github.com/consolelabs/handout/actions/workflows/ci.yml/badge.svg)](https://github.com/consolelabs/handout/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/promo/handout-bar/popover-calm-dark.png">
  <img src="docs/promo/handout-bar/popover-calm-light.png" alt="The Handout menu bar app: a drop area, three recent links with their days left, and the menu" width="460">
</picture>

</div>

## Why Handout

- **The link is yours.** It lives at your hostname, `https://s.example.com/<id>/report.pdf`, and stays the same when you update the file.
- **No Handout server, no Handout account.** Your machine serves the files through your own Cloudflare account.
- **Links end.** After 30 days by default, or when you say. You can see how many people opened each one.
- **Private when you need it.** Put an email login on one link and leave the others public.

## Install

You need a domain on Cloudflare. To try it without one, run `handout setup --quick`: it gives a random `trycloudflare.com` address that changes at every start.

```sh
brew trust consolelabs/tap                    # once
brew install consolelabs/tap/handout          # the command, macOS and Linux
brew install --cask consolelabs/tap/handout   # the menu bar app, macOS 13 or later

handout setup s.example.com                   # opens a browser for the Cloudflare login
handout add ./team-guide                      # prints the link and copies it
```

No Homebrew, or an upgrade from the old `share` command: see [Install and upgrade](docs/product/usage.md#install-and-upgrade).

![Terminal: hand out a folder, open the link, count the visitor, take the link down](demo/use.gif)

## What it does

| You want to | Do this |
|---|---|
| Send a file or a folder | `handout add <path>`, or drop it on the menu bar icon. The link keeps working after you delete the original |
| Send a guide | A folder gets its own page: images in a grid, videos inline, Markdown rendered (needs `pandoc`) |
| Show a running dev server | `handout add 3000` |
| Update what you sent | `handout refresh <id>`, same link |
| Set the end date | `--ttl 12h`, `7d` or `never` |
| Let only some people in | `--access email:a@example.com` or `domain:example.com`: Cloudflare emails them a one-time PIN |
| See who came | `handout hits <id>`: requests and unique IP addresses |
| Take it back | `handout rm <id>` |
| Keep links up while the machine sleeps | Store them in your own Cloudflare R2 bucket |
| Work as a team | One hostname, and each member publishes from their own machine |
| Let a coding agent publish | `handout skill --install` |

Dotfiles such as `.env` and `.git`, and symlinks, are never copied. All commands and options: [docs/product/usage.md](docs/product/usage.md).

## How it works

```
 visitor                      Cloudflare                 your machine
 opens the link ── HTTPS ──►  your hostname ── tunnel ──►  caddy on 127.0.0.1
                                                               │
                                                               ▼
                                                           the copy that
                                                           handout add made
```

`handout add` copies the file into one folder. A local web server serves only that folder, and an outbound Cloudflare Tunnel connects it to your hostname, so no port opens on your network. A login service brings the links back after a restart. More: [docs/how-it-works.md](docs/how-it-works.md) and [what Handout talks to](docs/SECURITY-TRANSPARENCY.md).

## Good to know

- **Links are live only while your machine is awake.** Visitors get a Cloudflare 530 error when it sleeps. The [R2 backend](docs/product/usage.md#r2-backend-links-that-stay-up-while-the-machine-is-off) removes this limit for files and folders.
- **A public link is not a secret.** The ID has 6 characters and can be guessed. Use `--access` for anything sensitive.
- **Private links** need Cloudflare Zero Trust on your account.
- **Members** use Workers VPC, a Cloudflare beta product. They are off until you turn them on.

## For developers

The command is one bash file, [`bin/handout`](bin/handout), which also holds the Worker. The app is Swift, in [`mac/`](mac).

```sh
git clone https://github.com/consolelabs/handout.git && cd handout
./install.sh                     # links bin/handout into ~/.local/bin
bash scripts/check.sh            # lint and the app tests
bash tests/handout.sh            # the test suite, no Cloudflare account needed
```

Start with [CONTRIBUTING.md](CONTRIBUTING.md), then [docs/README.md](docs/README.md), the index of all docs. Tokens, R2 and team setup: [docs/setup.md](docs/setup.md).

## License

[MIT](LICENSE). Made by [Console Labs](https://console.so).
