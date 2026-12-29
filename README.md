# Verovio SVG → MusicXML (Chrome and Firefox extension)

Pick a score engraved by Verovio on any web page and convert it to MusicXML 4.0.
The conversion is the XSLT 3.0 stylesheet `verovio-svg2musicxml.xsl`, run in the
browser by SaxonJS from its precompiled form `svg2musicxml.sef.json`.

Both browsers load the same folder, `extension/`. Its manifest declares the background
script twice: Chrome uses `service_worker`, Firefox uses `scripts`, and each ignores the
other. Chrome may list a manifest warning about this; it is harmless.

Requires Chrome 121 or Firefox 142 (desktop), or later.

## Install

Download the file for your browser from the
[latest release](https://github.com/lbrutti/verovio-to-musicxml-browser-extensions/releases/latest).
SaxonJS is included. Neither version updates itself: to update, install the newer release.

### Firefox

Download `verovio-musicxml-firefox.xpi`, open `about:addons`, click the gear menu →
**Install Add-on From File…** and select it.

### Chrome

1. Download `verovio-musicxml-chrome.zip` and unzip it into a folder you will keep.
2. Open `chrome://extensions`, turn on **Developer mode**, click **Load unpacked** and
   select that folder.

### From source

- Chrome: **Load unpacked**, as above, with the `extension/` folder.
- Firefox (removed when Firefox restarts): open `about:debugging#/runtime/this-firefox`,
  click **Load Temporary Add-on…** and select `extension/manifest.json`.

## Use

- Click the toolbar button → **Pick a score on the page**, then click the score.
  Verovio SVGs are outlined in blue, anything else in red. Esc cancels.
- **Convert all Verovio pages** converts every Verovio SVG on the page into one score
  (multi-page output from Verovio, in page order).
- Shortcut: Alt+Shift+M starts the picker (change it at `chrome://extensions/shortcuts`,
  or in Firefox: `about:addons` → gear menu → **Manage Extension Shortcuts**).

A result tab opens with the MusicXML, a summary, **Download .musicxml**, **Copy** and
**Download source SVG** (useful when a conversion looks wrong).

## Changing the stylesheet

After editing `extension/verovio-svg2musicxml.xsl`, recompile it from inside `extension/` and reload the extension:

    npx xslt3 -xsl:verovio-svg2musicxml.xsl -export:svg2musicxml.sef.json -nogo -relocate:on

## Releasing

The [release workflow](.github/workflows/release.yml) builds the Chrome zip, has Mozilla
sign the Firefox add-on and publishes both as a GitHub Release.

One-time setup: create API credentials at
https://addons.mozilla.org/developers/addon/api/key/ and save them as repository secrets
(Settings → Secrets and variables → Actions):

| Secret | Mozilla's name for it |
|---|---|
| `MOZILLA_ADDONS_API_KEY` | JWT issuer (`user:…`) |
| `MOZILLA_ADDONS_API_SECRET` | JWT secret |

For each release, raise `version` in `extension/manifest.json`, commit and push it, then
push a matching tag:

    git tag v1.0.1
    git push origin v1.0.1

Mozilla signs each version number only once, so a version that was already signed can't be
reused.

## Limits

- Only SVG that is part of the page DOM can be picked: not SVG shown through `<img>`,
  `<object>`, CSS backgrounds, closed shadow roots or cross-origin iframes.
- Extensions can't run on browser-internal pages (`chrome://`, `about:`), the Chrome Web
  Store, addons.mozilla.org or Firefox's reader view.
- The conversion runs on the result tab's main thread; very long scores can take a few seconds.

## Licenses

SaxonJS is Copyright Saxonica Ltd, used under the Saxonica license shipped with it.
