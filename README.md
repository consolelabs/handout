# Handout

Handout turns a file, a folder or a running dev server on your Mac into a link on your own domain.

<p>
<a href="#mac"><img src="docs/images/readme/get-homebrew.svg" height="36" alt="Install with Homebrew"></a>
<a href="https://github.com/consolelabs/handout/releases/latest"><img src="docs/images/readme/get-mac-app.svg" height="36" alt="Download the Mac app from GitHub"></a>
<a href="#linux"><img src="docs/images/readme/get-linux.svg" height="36" alt="Install on Linux"></a>
<a href="https://developers.cloudflare.com/fundamentals/manage-domains/add-site/"><img src="docs/images/readme/get-cloudflare.svg" height="36" alt="You need a domain on Cloudflare"></a>
</p>

Say you finished something for a client. This is the message you send:

> Hi, here are three directions for the homepage, and the quote:
> `https://s.larkstudio.example/b0ae98/north-cove-homepage/`

The address carries your name, not a file host's. This is what your client opens:

<p><picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/client-folder-dark.png">
  <img src="docs/images/readme/client-folder-light.png" alt="The page a client sees: the folder name, three homepage designs side by side, and a PDF quote to open">
</picture></p>

You made that page with one line. The folder had three pictures and a PDF in it, nothing else.

```sh
handout add north-cove-homepage
```

Handout copies the folder, prints the link and puts it on your clipboard. The files stay on your Mac and travel through your own Cloudflare account. There is no Handout server and no Handout account, and the page does not mention us.

## A report, or the thing itself

<table>
<tr>
<td width="50%"><code>handout add launch-check.md</code><br>The Markdown your agent wrote opens as a page people can read.</td>
<td width="50%"><code>handout add 3000</code><br>The prototype on <code>localhost:3000</code>, live on your client's phone.</td>
</tr>
<tr>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/client-report-dark.png"><img src="docs/images/readme/client-report-light.png" alt="A Markdown report on a phone, with headings and a table"></picture></td>
<td><img src="docs/images/readme/client-prototype.png" alt="A website prototype from a local dev server, open on a phone"></td>
</tr>
</table>

Your agent can send it too: `handout skill --install` teaches Claude Code to publish and give you the link.

## After you send it

```sh
handout hits b70f61       # 5 hits, 3 visitors, last 2026-12-25 12:28
handout refresh b70f61    # you fixed a typo: new content, same link
handout rm b70f61         # take it back; the link answers 404
```

You can forget the last one. A link ends by itself after 30 days, or when you say: add `--ttl` with `7d`, `12h` or `never`.

## Or skip the terminal

Drop the file on the menu bar icon. The link is on your clipboard, ready to paste.

<img src="docs/images/readme/menu-bar.png" alt="The Handout menu bar app: your domain, a drop area, and three recent links with the days they have left">

## Get your first link

### Mac

```sh
brew trust consolelabs/tap
brew install --cask consolelabs/tap/handout
```

Took the app from GitHub instead? Run the Linux lines too: the app needs the command.

### Linux

```sh
brew trust consolelabs/tap
brew install consolelabs/tap/handout
```

### Then, on both

```sh
handout setup s.yourdomain.com        # opens the Cloudflare login, once
handout add ~/Desktop/proposal.pdf    # prints your link
```

- Markdown pages: `brew install pandoc`.
- No domain yet: `handout setup --quick` gives a test address that changes at every start.

## Before you send one to a client

- **Keep your Mac awake.** Asleep, the link shows an error. For links that stay up, [use your own R2 bucket](docs/setup.md#4h-one-hostname-per-tenant-r2-on-the-origin-the-alias-fold-moving-the-origin).
- **Lock private work** with `--access email:client@northcove.example`. Without it, anyone can open the link, and its short ID can be guessed. [Set up the login](docs/setup.md#4e-private-links-the-api-token-for---access) once.
- **Check your dev server.** Visitors reach everything it serves. From folders, `.env`, `.git` and symlinks are never copied.

## More

[Every command](docs/product/usage.md) · [How it works](docs/how-it-works.md) · [What it connects to](docs/SECURITY-TRANSPARENCY.md) · [Teams on one domain](docs/product/usage.md#members) · [Changes](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

MIT licensed. Made by [Console Labs](https://console.so).
