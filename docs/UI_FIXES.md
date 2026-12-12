# Khudkibook — UI fixes + motion pass (on top of `ui-ux-revamp`)

> **Status: historical.** These fixes are already merged into the app. The
> current design system and screen inventory live in
> [`docs/UI_UX_REDESIGN.md`](UI_UX_REDESIGN.md). The entries below are kept
> because they explain *why* several non-obvious pieces of code look the way
> they do (download file naming, the subject-detail tab bar, the home header).

Apply these files **over** the `ui-ux-revamp` branch (they replace the same paths).

| File | What changed |
| --- | --- |
| `lib/widgets/ui.dart` | New `AppEntrance` staggered fade+rise; `AppCard` now has press-scale feedback; `AppPill` no longer overflows; richer `GradientCover`; `showAppSnack` takes a duration. |
| `lib/services/download_service.dart` | Download reliability fixes (see below) + `lastError`, `normalizeUrl`, `safeFileName`. |
| `lib/screens/home/home_tab.dart` | Header no longer collides with the menu button; subject grid cards no longer clip; entrance animations; trailing padding on rails. |
| `lib/screens/books/subject_detail_screen.dart` | Tab bar no longer overlaps the header pills; opaque tab strip; scrim for contrast; animated bookmark icon. |
| `lib/screens/books/book_detail_screen.dart` | Old download file naming restored, real error messages, view-URL fallback, animated download state. |

## 1. Home header overlapped the menu icon
The greeting sat in `FlexibleSpaceBar.title`, which is bottom-anchored and grows
*upwards* — with three lines it ran under the hamburger. The greeting now lives in
`background`, padded below the toolbar row, and a compact wordmark cross-fades into
the toolbar (inset past both the leading and action buttons) as you scroll.

## 2. Subject grid cards were cut off
The grid used `childAspectRatio`, so card height depended on screen width and the
name/code row fell outside the card. Replaced with `mainAxisExtent: 214` and a
fixed 112 px cover, so content height is deterministic on every device.

## 3. Subject detail tabs overlapped the pills
`SliverAppBar.bottom` draws *inside* `expandedHeight`. The header now reserves the
tab bar height (`expandedHeight: 248 + 50`, text `bottom: 50 + 16`) and the tab bar
sits on an opaque `surface` container so labels stay readable over cover art.

## 4. Downloads stopped working
Three causes, all fixed:

1. **File name mangling.** The redesign sanitised names with `[^A-Za-z0-9 _\-]`,
   which deleted the dot in `.pdf` and emptied Gujarati/Hindi titles — so every
   such material collapsed onto one colliding name and previously downloaded
   files stopped matching. `DownloadService.safeFileName` now strips only the
   characters Android actually rejects (`\ / : * ? " < > |`) and guarantees a
   `.pdf` suffix. `book_detail_screen` is back to the original
   `Name_type.pdf` shape, so pre-redesign downloads are recognised again.
2. **Strict status check.** The old code accepted only HTTP 200; Google Drive and
   Dropbox answer with 3xx redirects and 206 range responses. Now
   `validateStatus: (s) => s < 400`, `maxRedirects: 5`, 5-minute receive timeout.
3. **Drive/Dropbox share links.** `normalizeUrl` rewrites
   `drive.google.com/file/d/<id>/view` → `uc?export=download&id=<id>` and Dropbox
   `dl=0` → `dl=1`. HTML interstitials that masquerade as PDFs are detected and
   rejected instead of being saved as a broken file.

Also: partial files are deleted on failure, an already-present file on disk is
re-registered instead of re-downloaded, and every failure sets `lastError` with a
human-readable reason that the UI shows in the snackbar with a Retry action.

## 5. Motion + icons
* `AppEntrance` staggers list/grid items in (fade + 18 px rise, 260–700 ms,
  `easeOutCubic`), and respects the OS "remove animations" setting.
* Cards scale to 0.97 on press for tactile feedback.
* Download button, bookmark icon and progress bar animate between states
  (`AnimatedSwitcher`, `AnimatedSize`, tweened progress).
* Icon set unified on Material Symbols *rounded* variants:
  `segment_rounded`, `bookmarks_rounded`, `fact_check_rounded`,
  `history_edu_rounded`, `offline_bolt_rounded`, `travel_explore_rounded`,
  `auto_stories_rounded`, `download_for_offline_rounded`, `ios_share_rounded`,
  `swap_horizontal_circle_rounded`, `layers_rounded`.

## Applying
```bash
git checkout ui-ux-revamp
unzip -o khudkibook-ui-fixes.zip -d .
flutter analyze
flutter run
```
