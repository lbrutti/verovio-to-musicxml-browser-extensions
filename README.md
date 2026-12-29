# Verovio SVG → MusicXML (Chrome and Firefox extension)

Pick a score engraved by Verovio on any web page and convert it to MusicXML 4.0.
The conversion is the XSLT 3.0 stylesheet `verovio-svg2musicxml.xsl`, run in the
browser by SaxonJS from its precompiled form `svg2musicxml.sef.json`.

Both browsers load the same folder, `extension/`. Its manifest declares the background
script twice: Chrome uses `service_worker`, Firefox uses `scripts`, and each ignores the
other. Chrome may list a manifest warning about this; it is harmless.

Requires Chrome 121 or Firefox 142 (desktop), or later.

## Install

1. Download SaxonJS 2 from https://www.saxonica.com/download/javascript.xml, unzip it
   and copy `SaxonJS2.rt.js` into `extension/lib/`, if it isn't there already. It's only published on
   saxonica.com (the npm packages contain the Node build only).
2. Load the extension in your browser, as below.

### Chrome

Open `chrome://extensions`, turn on **Developer mode**, click **Load unpacked** and
select the `extension/` folder.

### Firefox

- Quick try (removed when Firefox restarts): open `about:debugging#/runtime/this-firefox`,
  click **Load Temporary Add-on…** and select `extension/manifest.json`.
- Permanent install: release Firefox only installs signed add-ons. Either
  - sign it yourself for free as an unlisted add-on (API keys from
    https://addons.mozilla.org/developers/addon/api/key/):
    `npx web-ext sign --source-dir=extension --channel=unlisted --api-key=… --api-secret=…`
    then open the `.xpi` it produces in Firefox, or
  - on Firefox Developer Edition, Nightly or ESR, set `xpinstall.signatures.required`
    to `false` in `about:config`, zip the contents of `extension/`, rename the zip to
    `.xpi` and open it in Firefox.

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

## Limits

- Only SVG that is part of the page DOM can be picked: not SVG shown through `<img>`,
  `<object>`, CSS backgrounds, closed shadow roots or cross-origin iframes.
- Extensions can't run on browser-internal pages (`chrome://`, `about:`), the Chrome Web
  Store, addons.mozilla.org or Firefox's reader view.
- The conversion runs on the result tab's main thread; very long scores can take a few seconds.

## Licenses

SaxonJS is Copyright Saxonica Ltd, used under the Saxonica license shipped with it.
