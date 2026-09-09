# Khudkibook UI/UX redesign

Warm, refined orange. Personalised home. Bottom-nav shell. Token-driven theme.

## Why the old UI held the app back

| Problem | Principle broken | Fix |
| --- | --- | --- |
| Every destination hidden in a hamburger drawer | Visibility of system status; recognition over recall | Persistent 5-tab bottom navigation |
| `Colors.orange` on white text (contrast ~2.4:1) | Accessibility (WCAG AA) | Darker brand `#EA6A12`, AA-compliant pairs |
| `Pridi` font used for 11px labels and 32px headings alike | Typographic hierarchy | Outfit (display) + Inter (UI/body) |
| Two near-identical 150-line theme copies, colours hard-coded per screen | Consistency | Single token layer + one `_build()` theme |
| Home showed the same grid to everyone | Personalisation | Greeting, semester chips, continue-reading, pinned subjects |
| Reader forgot your page every time | Continuity / user control | `ReadingProgressService` restores the exact page |
| "View" opened a fake in-app browser that could not render PDFs | No dead ends; one clear primary action | Single state-driven action: Download -> % -> Read now |
| Empty/error states dumped raw exception text | Help users recover from errors | Human copy + retry + secondary escape hatch |
| Semester switching buried in a separate flow | Fitts's law; user control | One-tap chip row, always in reach |
| Logo hot-linked from a third-party CDN | Performance, offline, branding | Vector-drawn `AppLogo`, instant and offline |

## New structure

```
lib/
  theme/
    app_colors.dart      colour tokens, per-type accents, cover gradients
    app_dimens.dart      4pt spacing, radii, motion, min touch target
    app_typography.dart  Outfit + Inter type scale
    app_theme.dart       one M3 theme builder for both brightnesses
    context_ext.dart     context.cs / tt / muted / surfaceAlt / outlineSoft
  state/app_state.dart   persisted personalisation (semester, pins, searches)
  services/reading_progress_service.dart
  widgets/ui.dart        SectionHeader, AppCard, AppPill, SemesterSelector,
                         GradientCover, showAppSnack
  screens/home/home_screen.dart  app shell (NavigationBar + IndexedStack)
  screens/home/home_tab.dart     personalised home content
```

Tabs: **Home · Search · Library · Community · You**. Each keeps its own state
via `IndexedStack`; tapping the active tab pops it back to the top.

## Design system

- **Brand** `#EA6A12` (ember orange), strong `#C1500A`, soft `#FFB472`.
- **Light** bg `#FFFBF7`, surface `#FFFFFF`, alt `#F6EEE7`, text `#1C1611`.
- **Dark** bg `#121010`, surface `#1C1917`, alt `#262120`, text `#F7F2ED`.
- **Type accents** book blue, syllabus green, paper orange, notes purple — so
  material type is readable at a glance, not just from a label.
- **Spacing** 4pt scale; **radii** 8/12/16/20/26/pill; **motion** 140/240/420ms
  with `easeOutCubic`, and every animation respects the OS *reduce motion*
  setting.
- Minimum 48dp touch targets, tooltips and `Semantics` labels on icon-only
  controls.

## Screen-by-screen

- **Home** — greeting by time of day + first name, branch/semester pills,
  search entry, semester chips, *Pick up where you left off* (real progress
  bars), *Saved subjects*, *Jump to* quick actions, then the subject grid with
  cover art and item counts.
- **Subject** — collapsing cover header with scrim, pin-to-home action,
  subject switcher, and tabs per material type (Books / Syllabus / Papers /
  Gujarati) instead of one long mixed scroll.
- **Material** — cover, metadata, and one primary action that reflects state:
  `Download to read` → `Downloading 42%` → `Read now`, plus share and an
  explicit note that reading works offline.
- **Reader** — restores the last page, page indicator + scrubber, night filter
  (inverted colour matrix), double-tap immersive mode, real error state.
- **Library** (was Downloads) — storage summary, filter field, per-file
  progress and "Finished" state, confirmed delete.
- **Search** — debounced (260ms), type filter chips, recent searches,
  suggestions, result counts.
- **You** — identity card on brand gradient, appearance, support, and a
  visually separated, confirmed sign-out.

## Compatibility notes

- `HomeScreen({branch, branchSlug, semester, urlPrefix})` is unchanged, so
  `AuthGate`, `DropDownPage` and `HomeRoute` need no edits.
- `PdfReaderScreen({title, filePath})` keeps its signature; `initialPage` is
  optional.
- `lib/widget/theme.dart` remains as a thin shim delegating to `AppTheme`, so
  any unmigrated screen still compiles.
- `main.dart` now provides `AppState` alongside `ThemeModel`; the legacy
  `globalBranch` / `globalSemester` / `globalBranchSlug` globals are kept.
- New files avoid `velocity_x` entirely and use `context_ext.dart` instead.

## Follow-ups worth doing next

1. Delete `book_viewer_screen.dart` (the placeholder webview) once nothing
   links to it.
2. Migrate `login_screen`, `register_screen` and `dropdown.dart` off
   `velocity_x` — they already inherit the new theme, but their layouts are
   still the old ones.
3. Add golden tests for `AppTheme.light()` / `dark()` to lock contrast in.
