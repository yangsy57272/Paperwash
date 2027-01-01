<h1 align="center">paperwash.</h1>
<p align="center"><b>Make your Mac feel like paper.</b><br>A monochrome desk, reading tools, display tones and Screen Time controls.</p>
<p align="center">
  <a href="https://github.com/yangsy57272/Paperwash/releases/latest">Download for macOS</a> ·
  <a href="#the-desk">Desk</a> ·
  <a href="#menu-bar">Menu bar</a> ·
  <a href="#screen-time">Screen Time</a> ·
  <a href="#browser-companion">Browser companion</a> ·
  <a href="#development">Development</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Screenshots/dark-desk.png">
  <img src="Screenshots/desk.png" alt="The Paperwash Desk with a quiet clock, application launcher, library, writer, browser and sketchbook">
</picture>

Paperwash is a native macOS utility for reading, study and intentional work. Its resizable Studio pairs an ink-dark navigation sidebar, editorial typography and an original monochrome paper photograph with a choice of light or dark interface. The menu bar gives you instant access to workspaces, display modes, timed focus and Guided App Lock.

## The Desk

- Start or end a focus session directly from the Desk. Pin and search applications, search your local reading library, and resume recent documents.
- Open the command palette with Command + K to find actions, navigate the Studio and switch workspaces; Command + 1–6 switches the main sections.
- Import PDFs, EPUBs and plain text. The reader remembers pages, chapters or scroll position. Save selected passages and margin notes, change reading size, or arrange a PDF and the writer side by side.
- Write and export Markdown notes. Sketch with a mouse or trackpad on a ruled notebook page and export PNG.
- Use an integrated quiet browser with grayscale webpages, suppressed CSS transitions and animations, user-initiated media playback, bookmarks and local HTML. Turn a text article into a reading-library document.

All of these tools belong to the same Paperwash app. Imported documents and notes stay in the local Desk directory.

## Interface appearance

Choose **System**, **Light** or **Dark** at the top of the Studio or bottom of the menu panel. The choice is saved across launches. System follows macOS appearance changes automatically. The dark palette extends to the Studio, command palette, reading tools, Writer, sketchbook, quiet browser start page and restriction screens. PDFs retain their document colors, and exported sketches use light paper.

<p><img src="Screenshots/desk.png" width="49%" alt="Paperwash light Studio"> <img src="Screenshots/dark-desk.png" width="49%" alt="Paperwash dark Studio"></p>

Your preferred interface theme is independent of the system-wide display filter and the active workspace.

## Menu bar

<p align="center"><img src="Screenshots/quick.png" width="36%" alt="Light menu bar panel with six display modes, focus, and app lock"> <img src="Screenshots/dark-quick.png" width="36%" alt="Dark menu bar panel with workspace, display and focus controls"></p>

Click the Paperwash icon or press **Control + Option + M** to open the panel anywhere. The Studio can stay closed.

- Switch directly between any saved workspace and the six display modes.
- Temporarily restore true color for 30 seconds, or expand **Fine tune** for the four filter sliders.
- Choose a 15-, 25-, 45- or 60-minute focus preset, start a session, see its live progress, and end the session using the workspace's normal restrictions and cooldown.
- Choose an app and duration, activate Guided App Lock, or request an unlock. Running and pinned apps are available directly in the picker.
- See the remaining focus or lock time in the macOS menu bar while a session is active.
- Switch the interface theme or open Studio for detailed settings.

The menu panel and Studio use the same saved workspace, focus session and Screen Time rules. Protected changes keep their waiting period and authorization requirements.

<p align="center"><img src="Screenshots/dark-quick-active.png" width="36%" alt="Expanded dark menu panel with filter sliders and an active focus countdown"></p>

## A display for reading

![Six display mode choices, an editorial paper preview, paper finishes and fine-tuning controls](Screenshots/appearance.png)

- Six modes for different times and tasks, including Paper, True color, Dusk, Amber, Ember and Red.
- Cotton, Graphite and Ivory finishes with adjustable grayscale, warmth, matte softness, stationary grain and software dimming.
- Individual monitor tone adjustments, a filter preview, three daily tone transitions and gradual adaptive evening adjustments.
- Per-application true-color exceptions and a 30-second true-color shortcut.
- Optional high-backlight software dimming, battery preference, temporal dithering controls and sharper font rendering on supported Macs.

A display restoration helper returns the captured settings on exit or unexpected process termination. Hardware support varies and the high-backlight and dithering features are optional.

## Workspaces

| Workspace | Suggested use |
| --- | --- |
| Study | Notes, reading, browser-based research and coursework |
| Writing | Essays, documents and reference material |
| Coding | Editors, terminals and technical reference |
| Night | Warmer, dimmer appearance for evening work |
| Creative | Full-color visual work |

Create, rename, duplicate and switch workspaces. Each saves its display settings, monitor adjustments, app and website rules, session timing and activation schedule. Set automatic workspace changes for specific hours or foreground applications.

## Focus

![The Focus page with a timer, allowlist and blocklist controls, website domains and Guided App Lock](Screenshots/focus.png)

Choose a work and break interval, choose an application allowlist or blocklist, and start focus. A strict cooldown makes early endings deliberate. Rules can stay active outside timed sessions.

**Guided App Lock** allows one selected application for a configurable interval. For example, allow Chrome together with Google domains and local HTML while other applications are restricted. Daily Screen Time rules still apply. Desk tools are unavailable during a single-app lock.

## Screen Time

![Application limits, website mode, enhanced protection and Guided App Lock](Screenshots/screen-time.png)

- Set individual app and website time allowances, recurring blocked hours or all-day restrictions. Add temporary pauses for applications.
- Daily budgets track foreground time independently of optional Insights history and reset at local midnight.
- Use an **Evening wind-down** to pause selected apps and domains until morning. A 15-minute reminder is available with notification permission.
- Request a five-minute extension once per restricted app or website per day, using macOS owner authentication.
- Optionally enable a rule passcode in **Screen Time → Passcode & rule changes**. Protected rules, counters and passcode verification data are backed up in the login Keychain. Weakening protected rules requires a ten-minute waiting period and authorization.

![A full-screen application restriction shield showing the allowed time and return controls](Screenshots/shield.png)

Restricted applications present a click-blocking shield that takes keyboard focus across connected displays. Return to a permitted app or wait for the restriction to expire. Enhanced protection requests Accessibility permission to intercept input to a restricted foreground app. The Screen Time page includes a five-second preview, a Guided App Lock duration setting and direct access to macOS Screen Time.

### Browser companion

Paperwash's built-in browser applies website rules immediately. Chromium-based browsers can use the supplied companion for site allowances, schedules, workspace domains and existing-tab overlays. The companion sends the current hostname through local native messaging when its browser is active. Search terms, URL paths and page titles stay in the browser.

1. Open **Focus → Connect browsers** in Paperwash.
2. Choose your browser and open its extensions page.
3. Enable Developer mode, choose **Load unpacked**, and select the revealed `BrowserExtension` folder inside Paperwash.app.
4. Save workspace domains or create a restriction in **Screen Time → Websites**. The browser toolbar indicator shows connection and rule status.

The companion is intended for Chrome, Edge, Brave, Arc and Vivaldi. Safari and Firefox have best-effort address-bar detection when Accessibility is enabled. A browser's private-window rules depend on its extension permissions. Local HTML remains available. The companion's popup and restriction pages follow the Paperwash interface theme. Reload the unpacked extension after a Paperwash update.

## Automation and activity

<p><img src="Screenshots/automation.png" width="49%" alt="Daily and per-app automation, adaptive appearance and wind-down"> <img src="Screenshots/insights.png" width="49%" alt="Illustrative local focus totals, app activity, goals and seven-day history"></p>

Track daily and weekly focused time, completed work intervals, blocked app attempts and foreground application use. Set goals, pause optional tracking, and clear activity history. The example screenshots contain fictional data.

### Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| Command + K | Find actions, workspaces, apps and documents |
| Command + 1–6 | Switch Studio sections |
| Control + Option + H | Open the Desk |
| Control + Option + M | Open or close the menu bar controls |
| Control + Option + P | Toggle the display filter |
| Control + Option + C | Temporarily show true color or resume |
| Control + Option + L | Toggle Guided App Lock |

Right-click the menu bar icon for a native action menu. Resize the Studio or enter full screen for more workspace.

## Download and run

Download `Paperwash-macOS.zip` from the [latest release](https://github.com/yangsy57272/Paperwash/releases/latest), unzip, quit any previous Paperwash instance, and move `Paperwash.app` to Applications. Use the same Applications location for updates so there is one installed copy. Your existing preferences and Desk data stay available.

The universal binary targets macOS 11 or later and was tested on an Apple M3 Mac running macOS 26.5.2. The app is locally ad-hoc signed; macOS may require approval in Privacy & Security to open a public download. Optional display controls and Accessibility availability vary by system. No account or subscription is required.

## Development

Paperwash is built with native Objective-C, AppKit, Quartz, PDFKit and WebKit. The browser companion uses Manifest V3 and native messaging. Build dependencies are Apple command-line tools and Node.js for extension tests.

```sh
./build.sh
./test.sh
```

The build creates a universal `build/Paperwash.app`. With other copies of Paperwash quit, run the display and restriction integration tests:

```sh
./build/Paperwash.app/Contents/MacOS/Paperwash --self-test
./test-restrictions.sh
./test-desk.sh
```

The tests cover native display restoration, interface palette changes, menu bar workspace and focus controls, workspace and focus rules, app and website allowances, scheduled restrictions, daily extensions, real activation shields, PDF and EPUB reading, notes, sketching, local persistence and the integrated browser gate. The integration tests briefly open test windows and use disposable fixture data.

Render demonstration screenshots:

```sh
./build/Paperwash.app/Contents/MacOS/Paperwash --render-preview ./Screenshots
```

## Platform and privacy

Paperwash is a personal workflow app enforced within the signed-in macOS session. macOS Force Quit, secure system controls and owner recovery remain available. Use the built-in macOS Screen Time settings for OS-managed enforcement that continues independently of Paperwash. The lock screen's system rendering limits the paper effect to supported native tones.

Workspace settings and optional activity summaries live in the app preferences. The Desk library, notes, drawings and browser policy live under `~/Library/Application Support/Paperwash`. The reading library contains locally imported copies of selected files. Optional rule protection uses the login Keychain. Browser website enforcement uses the foreground hostname and applies according to the available integrations.

See [Apple's Screen Time guide](https://support.apple.com/guide/mac-help/mchl630bc02f/mac), [native browser messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging) and [Chrome's declarative network request API](https://developer.chrome.com/docs/extensions/reference/api/declarativeNetRequest).

## License

MIT. Paperwash is an independent project inspired by paper-like displays and intentional computing.
