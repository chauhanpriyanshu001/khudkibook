# Khudkibook UI/UX redesign

Clay-terracotta brand, taken from khudkibook.in. Personalised home,
bottom-nav shell, token-driven theme, and a 60fps budget.

## Why the old UI held the app back

| Problem | Principle broken | Fix |
| --- | --- | --- |
| Every destination hidden in a hamburger drawer | Visibility of system status; recognition over recall | Persistent 5-tab bottom navigation |
| `Colors.orange` on white text (contrast ~2.4:1) | Accessibility (WCAG AA) | Clay brand `#CD5D33` (5.26:1 on white) |
| `Pridi` font used for 11px labels and 32px headings alike | Typographic hierarchy | Outfit (display) + Inter (UI/body) |
| Two near-identical 150-line theme copies, colours hard-coded per screen | Consistency | Single token layer + one `AppTheme` builder |
| Home showed the same grid to everyone | Personalisation | Greeting, semester chips, continue-reading, pinned subjects |
| Reader forgot your page every time | Continuity / user control | `ReadingProgressService` restores the exact page |
| "View" opened a fake in-app browser that could not render PDFs | No dead ends; one clear primary action | Single state-driven action: Download -> % -> Read now |
| Empty/error states dumped raw exception text | Help users recover from errors | Human copy + retry + secondary escape hatch |
| Semester switching buried in a separate flow | Fitts's law; user control | One-tap chip row, always in reach |
| Logo hot-linked from a third-party CDN | Performance, offline, branding | Vector-drawn `AppLogo`, instant and offline |
| Every play icon ran its own `AnimationController` | Rendering budget | One shared `FloatingArt` ticker; static `AppIcon` elsewhere |
| Skeletons each owned a shimmer controller | Rendering budget | One shared `ShimmerClock` for the whole app |

## New structure

```
lib/
  theme/
    app_colors.dart      colour tokens, per-type accents, cover gradients
    app_dimens.dart      4pt spacing, radii, motion, min touch target
    app_typography.dart  Outfit + Inter type scale
    app_theme.dart       one M3 theme builder for both brightnesses
    context_ext.dart     context.cs / tt / muted / surfaceAlt / outlineSoft
    page_transitions.dart  calm push/pop + fade used by the shell
  state/app_state.dart   persisted personalisation (semester, pins, searches)
  services/
    catalog_store.dart   file-backed catalog, per-branch, isolate-built index
    material_service.dart subject-level search + cover resolution
  widgets/
    ui.dart              SectionHeader, AppCard, AppPill, SemesterSelector,
                         GradientCover, showAppSnack, AppEntrance
    app_icon.dart        static icon wrapper (no per-icon animation)
    paper_art.dart       PaperStackArt / FloatingArt (the only ticker)
    skeleton.dart        shared-clock shimmer placeholders
    empty_state.dart     empty / error / inline-notice states
    confirm_bottom_sheet.dart  destructive-action sheet
  screens/home/home_screen.dart  app shell (NavigationBar + lazy tabs)
  screens/home/home_tab.dart     personalised home content
  screens/contributions/         contribute tab, upload flow, review queue
  models/                        contribution, badge and reward models
```

Tabs: **Home · Search · Library · Community · Contribute · You**. The shell
builds a tab lazily and keeps it alive afterwards, so switching tabs never
rebuilds a list and never restarts a scroll.

## Design system

- **Brand** `#CD5D33` (clay/terracotta, the exact colour on khudkibook.in),
  strong `#A84E2A`, deep `#7E3617`, soft `#F0A66E`, sand tints
  `#F9ECE2` / `#F7E3D3` / `#F4E2D3`.
- **Light** bg `#FCF8F5`, surface `#FFFFFF`, alt `#F7EFE9`, text `#1B1512`.
- **Dark** bg `#13100E`, surface `#1D1815`, alt `#29211C`, text `#F9F3ED`.
- **Type accents** book blue, syllabus green, paper terracotta, notes purple —
  so material type is readable at a glance, not just from a label.
- **Type** Outfit for display/headings, Inter for body/UI. Both are bundled in
  `assets/fonts/` and declared in `pubspec.yaml`; `google_fonts` runtime
  fetching is **disabled**, so typography is never a network dependency.
- **Spacing** 4pt scale; **radii** 8/12/16/20/26/pill; **motion** 140/240/420ms
  with `easeOutCubic`, and every animation respects the OS *reduce motion*
  setting.
- Minimum 48dp touch targets, tooltips and `Semantics` labels on icon-only
  controls.

## Screen-by-screen

- **Home** — greeting by time of day + first name, branch/semester pills,
  search entry, semester chips, *Pick up where you left off* (real progress
  bars), *Saved subjects*, then the subject grid with cover art and item
  counts, and the banner ad inline at the end of the feed (not as a second bar
  under the navigation). The *Official syllabus* / *Question papers* /
  *Offline library* quick action tiles were dropped: the same material is one
  tap away inside a subject, and the library already has its own tab.
- **Subject** — collapsing cover header with scrim, pin-to-home action,
  subject switcher, and tabs per material type (Books / Syllabus / Papers /
  Gujarati) instead of one long mixed scroll.
- **Material** — cover, metadata, and one primary action that reflects state:
  `Download to read` → `Downloading 42%` → `Read now`, plus share and an
  explicit note that reading works offline.
- **Reader** — restores the last page, page indicator + scrubber, night filter
  (inverted colour matrix), double-tap immersive mode, real error state. Page
  progress is written on a 1.2s debounce instead of on every page turn.
- **Library** (was Downloads) — storage summary, filter chips
  (All / In progress / Finished), search field, per-file progress and
  "Finished" state, confirmed delete.
- **Search** — debounced (180ms), scope chips, recent searches, suggestions,
  result counts. Results are grouped by *subject*, not by file, because
  students search for "OS" not for a specific PDF name.
- **Community** — a real chat instead of one hard-wired room: a room rail (the
  shared room, your batch, every other batch), reactions (👍 ❤️ ❓), threads for
  replies, report/remove, search over the loaded history and *load earlier
  messages* to page back. Bubbles are repaint-boundaried so a new message does
  not repaint the whole list.
- **You** — identity card on brand gradient, appearance, support, and a
  visually separated, confirmed sign-out.
- **Onboarding** — three steps (course → branch → semester) with a progress
  rail instead of three dropdowns stacked on one sheet.
- **Appearance** — two honest previews of light and dark rather than radio
  buttons for a two-state choice.

## Community chat data model

- `chat_rooms/{roomId}` — the room itself: `general` for everybody,
  `batch_<branch>_<semester>` for one batch.
- `chat_rooms/{roomId}/messages/{id}` — a message. Its reaction map and its
  reply counter live on the document, so the room list shows "3 replies"
  without reading a single thread.
- `chat_rooms/{roomId}/messages/{id}/replies/{id}` — the replies of one
  message. Replies live in a subcollection instead of a `parentId` field, so
  the room query stays a single `orderBy` and every thread is read with the
  same cheap query.
- `reports/{id}` — a flagged message. Only moderators can read the queue.

`firestore.rules` opens the reads, requires a signed-in student to post, pins
the author of every message, and lets only the author (or a moderator) remove
one. `firestore.indexes.json` holds the composite indexes the chat queries
use. The screens never touch Firestore directly — they talk to
`ChatRepository`, which is what makes the chat testable without a project.

## Chat moderation

- **Report** — any student can flag a message. The report copies the text, the
  author and the room into itself, so the evidence survives the removal.
- **Queue** — the shield button in the chat app bar opens the queue
  (`ModerationScreen`). Every report shows the flagged text, the author, the
  room and who reported it. A moderator can open the room, remove the
  message, mute the author, or dismiss a false alarm. Closed reports stay in
  the queue as a record (`resolved`, `resolvedBy`, `action`).
- **Mute** — `users/{uid}.chatBannedUntil` is the mute. While it is in the
  future the student cannot post or reply (enforced in the rules, not just in
  the UI) and the composer says until when. A student cannot shorten or clear
  their own mute; only a moderator can set it.
- **Word filter** — the app masks the spam words before sending, and the
  rules refuse them outright, so a patched client cannot slip them through.
  The two lists have to stay in sync (`ChatModeration` and `isCleanText` in
  `firestore.rules`).
- **Promoting moderators** — a profile with `isAdmin: true` can read the
  queue. Promote somebody by editing that flag in the Firebase console.

## Automatic moderation

The chat screens do not decide what is abusive on their own. Three layers
check every message, and each one catches what the layer above it missed.

1. **The app** — `ChatModeration.screen` (in `lib/services/chat_moderation.dart`)
   reads a message before it is sent. It knows English, Hindi and Gujarati
   words, ignores the tricks people use to hide them (`f.u.c.k`, `FUC K`,
   `fuuuck`, `f*ck`), and leaves words that merely contain a listed word
   alone (`hacking` is not `hack`). The verdict is one of three:
   - `clean` — the message goes out as it is.
   - `masked` — the rude word is replaced by stars (`you are an *****`) and
     the message is still posted.
   - `blocked` — the message is not sent at all. The chat screen puts the
     text back into the composer and says why.
2. **The rules** — `isCleanText` in `firestore.rules` refuses the same words
   on the server, so a patched client cannot post them either. The rules and
   the app read the same list; `test/chat_moderation_test.dart` fails when the
   two drift apart.
3. **The clean-up function** — `functions/index.js` watches new messages and
   replies. If one still gets through (an older app version, a patched
   client), the function deletes it and writes a record to `moderation_log`,
   which only moderators can read. It uses the same list
   (`functions/wordlist.json`, kept in sync by the same test).

Deploying the function needs the Blaze plan:

```
firebase login                                # the account that owns the project
firebase deploy --only functions
```

The rules and the function are two halves of one change: the rules stop the
message, the function removes the message that already slipped through.

## Contributions

The sixth tab is where a student gives something back. It follows
`CONTRIBUTIONS-WEB-APP-GUIDE.md`.

- **Contribute** (`screens/contributions/contributions_screen.dart`) — three
  inner tabs: *Uploads*, *Rewards*, *Badges*. A points header shows the
  balance, the number of approved uploads and the number of badges; the
  upload action is a floating button on the tab, and a moderator also gets
  the shield button that opens the review queue.
- **Upload** (`contribution_upload_screen.dart`) — semester chips, the
  subject picker from the catalog, the type chips (notes, practical, PYQ,
  paper solution), title, year, description, the PDF picker (20MB max) and
  the rights checkbox. The file goes to
  `contributions/{uid}/{timestamp}_{safeName}` in Storage; the document
  waits as `pending` until a moderator looks at it.
- **Track** — every upload shows its status pill (waiting, approved,
  rejected) and a rejected one shows the moderator's note, so a student
  knows what to fix instead of guessing.
- **Earn** — an approved upload is worth 20 points
  (`ContributionsService.pointsPerUpload`). The points land on
  `users/{uid}.points` and every change is written to `pointTransactions`,
  so the balance can always be explained.
- **Badges** — `first_upload`, `rising_star` (5 uploads), `champion` (25
  uploads), `subject_pioneer`, `century` (100 points) and `scholar` (500
  points) live in `users/{uid}.badges[]`. The tab shows what is earned and
  what is still out of reach, with the progress towards it.
- **Redeem** — a reward can be asked for only when the balance covers it;
  the request spends the points at once and a rejected request gives them
  back. When the `rewards` collection is empty the app falls back to
  `Reward.catalogue`, so the tab is never dead.
- **Review** (`contribution_review_screen.dart`) — moderators approve or
  turn down uploads and fulfil or turn down reward requests.
- **Profile** — the *You* tab carries the same numbers (points, uploads,
  badges) and a shortcut back into the contribution tab.

The screens never touch Firestore directly: they talk to
`ContributionsRepository`, implemented by `ContributionsService`, so the tab
can be tested against a fake (see `test/contributions_screen_test.dart`).

`firestore.rules` lets a student create their own contribution and read
their own uploads, and lets anybody read the active rewards. Only admins
review uploads and handle redemptions. A student may lower their own
`points` (that is the spend) but never raise them, and cannot touch
`isAdmin`, `badges` or `contributionsCount`. `storage.rules` keeps the
uploads to PDFs of 20MB, writable only by their owner.

## Performance notes

- One ticker in the whole app: the home hero `FloatingArt`. Everything else
  that used to animate uses static icons or implicit animations.
- Skeletons share a single `ShimmerClock` ticker that stops as soon as the
  last placeholder leaves the tree.
- The catalog is cached per branch on disk, parsed once, and the search index
  is built in an isolate so the UI thread never parses 12MB of JSON.
- 17,039 of 17,250 subjects share a generic `bg.webp` cover, so the app
  resolves a deterministic gradient instead of downloading a placeholder
  image for each one.
- The chat stream is created once per room and shared by every listener.
- The home hero keeps its own height inside the collapsing app bar: the
  flexible space shrinks as the user scrolls, so the content is anchored to
  the bottom of the panel and clipped by it instead of being squeezed into a
  box that is too small (which overflowed by ~57px on a 375pt screen).
- Ads are rendered through a platform view, and Android refuses to create the
  same platform view twice ("Trying to create an already created platform
  view"). The banner is therefore created once by `AdService`, published only
  after `onAdLoaded`, mounted with a stable key and released a frame after
  the widget leaves the tree. The interstitial is detached from the cache
  before it is shown, so two of them can never overlap.

## Compatibility notes

- `HomeScreen({branch, branchSlug, semester, urlPrefix})` is unchanged, so
  `AuthGate`, `DropDownPage` and `HomeRoute` need no edits.
- `PdfReaderScreen({title, filePath})` keeps its signature; `initialPage` is
  optional.
- `main.dart` provides `AppState` alongside `ThemeModel`; the legacy
  `globalBranch` / `globalSemester` / `globalBranchSlug` globals are kept.
- `velocity_x` has been removed from `pubspec.yaml`; the app is plain
  Flutter with `context_ext.dart` for ergonomics.
- `lib/widget/theme.dart` (the old `MyTheme` shim) was deleted once every
  caller moved to `AppTheme`.

## Follow-ups worth doing next

1. Delete `book_viewer_screen.dart` once nothing links to it — it is now a
   download-first landing page that duplicates the material screen.
2. Add golden tests for `AppTheme.light()` / `dark()` to lock contrast in.
3. Move the 12MB catalog off the main asset bundle into a CDN chunk that the
   app can download and version, instead of shipping it inside the APK.
