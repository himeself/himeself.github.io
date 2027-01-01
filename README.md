# Sido · realsido.com

Double-click **run-site.bat** to preview at http://localhost:8081/. Press Ctrl+C in the server window to stop. To use another port, run `./run-site.ps1 -Port 8082` in PowerShell. Both launchers accept `-NoBrowser`.

## Where to edit

| Change | Location |
| --- | --- |
| Homepage and journal card | `index.html` |
| Journal entry | `article/2025-01-03_PLACEHOLDER.html` |
| Shared layout and six themes | `assets/content/stylesheets/new-site.css` and `themes.css` |
| Client catalog | `assets/content/scripts/clients.js` |
| Config and script downloads | Add files under `archive/configs/` and list them in `assets/content/scripts/configs-data.js` |
| Resource packs | `resource-packs.html` and `archive/packs/` |
| Showcase playlist | `assets/content/scripts/showcase.js` |
| Active clips | `assets/content/media/showcase/interface-fixed.mp4` and `skywars.mp4` |
| Homepage messages | `assets/content/misc/motd.txt` |

Keep download paths relative to the HTML page. When changing a published stylesheet or script, update its `?v=` value on the pages that load it.
