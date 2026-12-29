<h1 align="center">paperwash.</h1>
<p align="center"><b>A calmer, more intentional Mac.</b><br>Paper-like displays, task-specific workspaces and distraction-free sessions.</p>
<p align="center">
  <a href="https://github.com/yangsy57272/Paperwash/releases/latest">Download for macOS</a> ·
  <a href="#workspaces">Workspaces</a> ·
  <a href="#chrome-companion">Chrome companion</a> ·
  <a href="#development">Development</a>
</p>

![Paperwash's monochrome appearance workspace with reading preview and display fine-tuning](Screenshots/appearance.png)

Paperwash is a native macOS utility that combines a paper-inspired display finish with focus tools. Build a workspace for the kind of work you're doing, customize its appearance and rules, and switch between tasks from the main window or menu bar.

## Workspaces

| Workspace | Suggested use |
| --- | --- |
| Study | Notes, reading, browser-based research and coursework |
| Writing | Essays, documents and reference material |
| Coding | Editors, terminals and documentation in muted color |
| Night | Warmer, dimmer appearance for evening work |
| Creative | Full-color display for visual work |

Create, rename, duplicate or remove workspaces. Each stores its own paper finish, independent monitor tone adjustments, app and website rules, work and break durations, strict cooldown, assigned apps and schedule. Click a workspace to activate it or switch from the menu bar. The default app lists are suggestions you can edit.

## A display for reading

- Three finishes: Cotton, Graphite and Ivory.
- Adjustable grayscale, warmth, matte softness, stationary grain and software dimming.
- Live preview and separate tone/texture settings for connected displays. Grayscale is a system-wide setting.
- Adaptive evening warmth and dimming, optional daily schedules and automatic workspace switching when assigned apps become active.
- Temporary true color for 30 seconds, without losing the current finish.

## Focus

![The Focus page, showing a work timer, application rules, website rules, App Lock and daily app limits](Screenshots/focus.png)

Choose work and break durations and configure an allowed or blocked app list. Start a focus session to activate those rules. Use a strict cooldown to make ending a session early an intentional choice. Rules can also stay active outside timed sessions.

**Guided App Lock** keeps you in one selected application, such as Chrome for Google Search and local HTML documents, for a configurable duration. A restriction shield appears if you attempt to use another app. Early unlocking uses macOS owner authentication; the selected app's own Screen Time limits still apply. Open documents and background tasks are preserved.

## Screen Time

![Paperwash Screen Time with app allowances, restriction status, enhanced protection and Guided App Lock](Screenshots/screen-time.png)

Add an application, choose a daily time allowance, optionally set recurring blocked hours, or pause the app for a specified period. Daily counters reset at local midnight and continue measuring foreground screen time during passive reading or video. These counters are independent of Insights, so pausing tracking or clearing history does not reset an active allowance.

When a restricted app becomes active, Paperwash presents an opaque, click-blocking shield on all connected displays, takes keyboard focus and temporarily disables ordinary app switching while the shield is visible. The countdown shows the next available time. Return to another permitted app without ending the restriction, or authorize five minutes of emergency access using macOS owner authentication. At expiry the restriction releases automatically. The original presentation options are restored when the shield closes.

![Example of the fullscreen Screen Time access shield with a countdown and return and emergency-access controls](Screenshots/shield.png)

The **Screen Time** page includes a five-second shield preview, a configurable Guided App Lock duration and protection for modifying, disabling or removing limits. Enhanced protection optionally requests macOS Accessibility permission to suppress input when a restricted app becomes foreground before the shield appears. Paperwash only checks the foreground app and input-event category; it does not record keystrokes. The shield works without that optional permission.

Paperwash's limits are enforced while Paperwash is running. Its normal Quit action can require owner authentication and system Force Quit remains available. For OS-managed restrictions that continue even when Paperwash is closed, use the **Open macOS Screen Time** button and configure Apple’s **Block at end of limit** option. See [Apple's Screen Time guide](https://support.apple.com/guide/mac-help/mchl630bc02f/mac) and [Guided Access guide](https://support.apple.com/guide/iphone/lock-iphone-to-one-app-iph7fad0d10/ios).

### Chrome companion

Website rules support allowlists and blocklists of domains, applying to main-page navigation in Chrome. HTTP(S) tabs that are already open receive a temporary focus overlay so they can resume without reloading. Local HTML and browser settings remain accessible. The extension uses local native messaging without browsing-history collection.

1. Open Paperwash, select **Focus**, and click **Connect Chrome**. This registers Paperwash's local messaging host.
2. In Chrome, open `chrome://extensions`, enable Developer mode and click **Load unpacked**.
3. Select the `BrowserExtension` folder revealed by Paperwash, located in the app's `Contents/Resources` directory.
4. Set a website rule, save domains, and start a focus session or enable rules outside sessions. The Chrome toolbar companion indicates whether rules are active.

The companion supports Google Chrome through an unpacked extension. If Paperwash is moved to another folder, click Connect Chrome again to update the native host location.

## Automation and insights

<p><img src="Screenshots/automation.png" width="49%" alt="Automation settings for schedules, assigned apps, adaptive appearance and continuity"> <img src="Screenshots/insights.png" width="49%" alt="Illustrative local activity dashboard with focus totals, app usage, seven-day chart and goals"></p>

- Schedule workspaces at specific local times, including overnight windows, and assign foreground apps to specific workspaces. Active focus sessions and App Lock take precedence over automatic switching.
- Review daily focused time, completed work intervals, blocked app attempts, foreground app usage and a seven-day chart.
- Set daily and weekly focus goals. Activity stays on the device, and tracking can be paused or cleared. The Insights screenshot uses fictional example data.

### Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| Control + Option + P | Toggle the current paper mode |
| Control + Option + C | Temporarily show true color / resume |
| Control + Option + L | Toggle App Lock |

## Download and run

Download `Paperwash-macOS.zip` from the [latest release](https://github.com/yangsy57272/Paperwash/releases/latest), unzip, and open `Paperwash.app`. You can move it to Applications. The universal binary targets macOS 11 or later and was tested on an Apple M3 Mac running macOS 26.5.2. The app is locally ad-hoc signed; a public download may require macOS's Open Anyway flow. No account or subscription is required.

## Development

Paperwash is built with native Objective-C, AppKit, Quartz and Core Graphics. The browser companion uses Manifest V3 and native messaging. It has no third-party build dependencies beyond the Apple command-line tools and Node.js for extension tests.

```sh
./build.sh
./test.sh
```

The build creates `build/Paperwash.app` with an Apple silicon and Intel executable. Quit other copies of Paperwash before running the display smoke test:

```sh
./build/Paperwash.app/Contents/MacOS/Paperwash --self-test
```

The tests cover workspace selection, focus and break transitions, strict cooldown, allow/block rules, the independent daily-limit ledger, scheduled restriction expiry, temporary color, and browser rule generation. The display smoke test checks native filtering and restoration on the current display. The following additional integration tests briefly present the shield and launch a disposable test application to verify real activation notifications, keyboard focus, return, re-blocking and automatic expiry. Quit other copies of Paperwash before running them:

```sh
./test-restrictions.sh
```

To render the interface screenshots with fictional demonstration data:

```sh
./build/Paperwash.app/Contents/MacOS/Paperwash --render-preview ./Screenshots
```

## Implementation notes

Paperwash stores workspaces and local usage summaries in its app preferences. Native display gamma tables and grayscale control provide the paper tones; the stationary texture is a click-through overlay. A restoration helper restores the captured display state on normal exit or an unexpected process termination. Gamma support varies by display, and grayscale uses a privately resolved macOS function. The secure Mac lock screen controls its own rendering; keeping native tones active is best-effort and the desktop grain overlay is suspended while locked. Paperwash enforces restricted foreground apps with an access shield and optional input suppression. It is a personal workflow tool running in the user session. Apple’s OS-level Screen Time or managed kiosk controls are the appropriate mechanisms for enforcing device-wide restrictions independently of Paperwash.

See [Apple's display transfer documentation](https://developer.apple.com/documentation/coregraphics/cgsetdisplaytransferbytable(_:_:_:_:_:)) and [Chrome native messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging) for the underlying platform mechanisms.

## License

MIT. Paperwash is an independent project inspired by the idea of making a modern display feel more like paper.
