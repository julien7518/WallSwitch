# WallSwitch website

The official product site for WallSwitch, built with Vite, vanilla TypeScript,
HTML and CSS. It has no runtime dependencies and no third-party JavaScript.

The interactive macOS desktop is a visual simulation. It never touches the
visitor's real wallpaper.

## Requirements

- Node.js 22.12 or later (Node 24 is used in CI)
- npm

## Local development

```bash
cd website
npm install
npm run dev
```

Vite prints the local URL (normally `http://localhost:5173/`).

## Production build

```bash
cd website
npm run build
npm run preview
```

`npm run build` type-checks the TypeScript and writes the static site to
`website/dist/`.

## Project structure

```text
website/
├── art/                     Editable SVG sources and the source app icon
├── public/                  Deployed static assets (icon, OG image, wallpapers)
├── src/
│   ├── components/
│   │   ├── DesktopDemo.ts   Simulated desktop, WallSwitch app and image chooser
│   │   └── Download.ts      Latest-release lookup and link upgrades
│   ├── styles/
│   │   ├── global.css
│   │   ├── hero.css
│   │   ├── demo.css
│   │   └── sections.css
│   ├── main.ts
│   └── vite-env.d.ts
├── index.html
├── package.json
├── tsconfig.json
└── vite.config.ts
```

The page content is static HTML so it is readable without JavaScript, good for
SEO, and keeps the initial bundle tiny. TypeScript only handles the demo and
the release lookup.

## Assets

The app icon comes from the macOS application. The wallpapers and social card
are original SVG artwork in `art/` and are exported to WebP/JPEG.

Regenerate the wallpapers after editing an SVG:

```bash
cd website
rsvg-convert -w 2400 -h 1500 -o art/wallpaper-light.png art/wallpaper-light.svg
rsvg-convert -w 2400 -h 1500 -o art/wallpaper-dark.png art/wallpaper-dark.svg
rsvg-convert -w 2400 -h 1500 -o art/wallpaper-coast.png art/wallpaper-coast.svg
rsvg-convert -w 2400 -h 1500 -o art/wallpaper-forest.png art/wallpaper-forest.svg
cwebp -quiet -q 84 -m 6 -mt art/wallpaper-light.png -o public/wallpapers/light.webp
cwebp -quiet -q 84 -m 6 -mt art/wallpaper-dark.png -o public/wallpapers/dark.webp
cwebp -quiet -q 84 -m 6 -mt art/wallpaper-coast.png -o public/wallpapers/coast.webp
cwebp -quiet -q 84 -m 6 -mt art/wallpaper-forest.png -o public/wallpapers/forest.webp
```

Regenerate the social card and touch icon:

```bash
cd website
rsvg-convert -o art/og.png art/og.svg
sips -s format jpeg -s formatOptions 88 art/og.png --out public/og.jpg
rsvg-convert -o public/apple-touch-icon.png art/apple-touch-icon.svg
sips -z 64 64 art/icon.png --out public/favicon.png
```

`art/wallpaper-*.png` and `art/og.png` are ignored build intermediates.

## Interactive demo

The demo simulates a Mac desktop and the real WallSwitch window inside the
page. It is a UI simulation only: it never changes the visitor's wallpaper,
login items or system settings.

- **Appearance**: click either wallpaper preview card, or use the WallSwitch
  status item in the menu bar. A callout under the status item points to it
  until the menu is opened for the first time. The status menu switches
  appearance, opens the window and quits, with arrow-key, Home/End, Escape and
  outside-click handling.
- **Wallpapers**: the light slot starts with `dunes.webp` and the dark slot
  with `ridge.webp`. **Choose Image…** opens a simulated image chooser with
  four options (`dunes`, `ridge`, `coast`, `forest`) and a focus trap; Cancel,
  Escape and the backdrop close it. The trash button clears a slot, showing an
  empty placeholder and gradient desktop until a new image is chosen.
- **Settings**: the switches really toggle in the simulation. Dock and menu bar
  switches add or remove those icons; the language menu localizes the app
  window, status menu and chooser (English, French, Spanish, German, or the
  browser language for System Default). Open at login is a visual state only.
- **Window lifecycle**: the red traffic light closes the window. Quit hides the
  window, Dock icon and status item. The desktop overlay and, when available,
  the Dock or status menu reopen the app.
- **Accessibility**: controls are native buttons, switches and radio inputs with
  visible focus, labels, `inert` background content under the dialog and a
  polite live region for change announcements.

## Release lookup

`src/components/Download.ts` requests the latest stable release from the
GitHub Releases API once. It finds the `.dmg` asset by name and upgrades every
`[data-download]` link and release-page link. The release version is filled in
only when the request succeeds; the simulated app footer also shows it.

If GitHub is unreachable, rate-limited, or the release has no DMG, the page
keeps working: download links point at the GitHub Releases page, the download
button changes to "View latest release", and no version number is invented.

## GitHub Pages deployment

The workflow is `.github/workflows/website.yml`. It:

- runs on pushes to `main` that touch `website/**` or the workflow itself;
- can be started manually with **Run workflow**;
- installs with `npm ci` from `website/package-lock.json`;
- builds `website/dist`;
- deploys with the official GitHub Pages actions.

### Required repository setting

In **Settings → Pages → Build and deployment**, set **Source** to
**GitHub Actions**. No branch/folder selection is needed.

The expected URL is <https://julien7518.github.io/WallSwitch/>.

The Vite `base` is `/WallSwitch/`. If the repository is renamed, update `base`
in `vite.config.ts`, the canonical/OG URLs in `index.html`, and the GitHub links
in `index.html`.

The application's existing release workflow is not modified.

## Notes

- No continuous animations, timers, polling or animation loops.
- The dark wallpaper is only requested when the demo approaches the viewport or
  when Dark Mode or the chooser needs it. The light wallpaper is preloaded at
  low priority; chooser thumbnails load on first open.
- All motion is reduced when `prefers-reduced-motion` is set.
- The app strings mirror `WallSwitch/Localizable.xcstrings`; the demo interface
  stays localized inside its own simulated window and menus.
- The site uses system fonts only.
