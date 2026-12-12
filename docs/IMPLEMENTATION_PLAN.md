# Khudkibook – Implementation Plan (living document)

Last updated: 2026-11-25 · Legend: `[x]` done, `[~]` in progress, `[ ]` pending.

Source of truth: `/Users/prafulbhai/Khudkibook/khudkibook` (this Firebase app).
The duplicate exploratory Flutter project that was briefly created at the workspace root has been moved out of the workspace.

## Product decisions

- **Local-first decode:** the 12-digit enrollment number is decoded on-device. No network call, no spinner, no GTU portal access.
- **Never block:** signup works even if a code is unknown or a user skips fields. Profile completion is a nudge, not a gate.
- **Editable estimates:** semester is calculated and can be changed in the existing onboarding step.
- **Type-specific catalogs:** institute and branch codes are resolved against the program-type table (`BE`, `DI`, `ME`), never a global map.
- **Name snapshots:** store both raw codes and the resolved names at the time of entry, because GTU renames institutes (code `663`: Balaji Institute of Engineering & Technology → Noble Star Diploma Engineering College).
- **No personal-data scraping:** names/emails/photos are not derivable from the number and are not fetched from GTU portals.

## Enrollment format

`YY-CCC-TT-BB-NNN`

| Part | Meaning | Example (`216630316001`) |
|---|---|---|
| `YY` | Admission year (2000 + value) | `21` → 2021 |
| `CCC` | Institute code (type-specific) | `663` |
| `TT` | Program/entry type | `03` → Diploma |
| `BB` | Branch code (type-specific) | `16` → Information Technology |
| `NNN` | Student serial | `001` |

Type table:

| Code | App course id | Label | Duration | Start sem | GTU catalog | Verified from |
|---|---|---|---|---|---|---|
| `01` | `be` | Regular degree (BE/B.Tech) | 8 | 1 | `BE` | `180190119119` |
| `31` | `be` | D2D / lateral entry | 8 | 3 | `BE` | community format reference |
| `03` | `diploma` | Diploma | 6 | 1 | `DI` | `216630316001` |
| `07` | `me` | Master (ME/M.Tech) | 4 | 1 | `ME` | `200190739005` |

Unknown types show a manual selector; codes are never guessed.

Semester formula (July session start):
`elapsed = (now.year - admissionYear) * 2 - (now.month < 7 ? 1 : 0)`,
`semester = clamp(startSemester + elapsed, startSemester, duration)`,
`completed = elapsed > duration - startSemester`.

Verified: BE 2024 in Nov 2026 → semester 5; D2D 2024 → semester 7; Diploma 2021 → Completed.

## Checklist

### 1. Existing app baseline
- [x] Firebase auth, Firestore profile, provider state, themed shell and navigation already in this app
- [x] Course ids confirmed from the live catalog: `diploma`, `be`, `me`

### 2. Core decoder and semester calculation
- [x] `lib/utils/enrollment.dart` – normalize, validate, parse, type config, estimate, catalog lookup
- [x] `lib/utils/gtu_catalog_data.dart` – generated BE/DI/ME code tables
- [x] `test/enrollment_test.dart` – 25 tests green covering 4 types, both verified enrollments, invalid inputs, month boundary, completion and unknown codes

### 3. Bundled GTU catalogs
- [x] Generator: `tool/generate_catalog.py` (browser User-Agent required; GTU returns 403 otherwise)
- [x] Snapshot: 141 BE / 163 DI / 74 ME institutes; 73 / 41 / 90 branches
- [x] Year-aware rename snapshot for DI `663` (2021 → Balaji, current → Noble Star)
- [x] Branch codes stay program-specific (`39` = Nano Technology in BE, Mechanical Energy Engineering in ME)

### 4. Profile persistence
- [x] `lib/models/user_model.dart` – added `enrollmentNumber`, `admissionYear`, `programTypeCode`, `college`
- [x] `lib/services/auth_service.dart` – register/update write decoded fields when supplied
- [x] `firestore.rules` – registration and update allow the four new fields
- [x] `lib/state/app_state.dart` – existing provider hydration kept intact

### 5. Signup and complete-profile flow
- [x] `lib/screens/auth/register_screen.dart` – optional enrollment field with instant local preview
- [x] Decoded college, course, branch and semester are passed into the new Firestore profile
- [x] `lib/dropdown.dart` – optional enrollment quick-fill on step 1 for existing users
- [x] Existing profile values prefill the same 3-step flow on login
- [x] Old accounts without an enrollment number are routed to that flow, with Skip for now instead of a login gate
- [x] Unknown codes leave manual selectors active instead of blocking
- [~] Debounced username availability and autosaved draft are not implemented yet

### 6. App shell and navigation
- [x] Existing bottom navigation, Home and Profile screens reused
- [x] HomeScreen still receives branch/slug/semester/urlPrefix exactly as before
- [x] Catalog load remains cached in `CatalogService`; decode itself is instant
- [ ] Profile summary and dismissible completion banner still to add

### 7. Verification
- [x] `flutter test test/enrollment_test.dart`: 25/25 green
- [x] `flutter test test/profile_completion_test.dart`: 4/4 green
- [x] Full `flutter test`: 133/133 green
- [x] Full `flutter analyze`: no errors or warnings; 62 pre-existing `material.dart` deprecation infos remain

## Known limitations / next steps

- Keep all future work in this folder; no second Flutter project should be created at the workspace root.
- Username availability is local-only; hook it to a backend query before promising uniqueness.
- Manual override for admission year is stored but not yet exposed in the onboarding UI.
- GTU catalogs are a snapshot; refresh by re-running `tool/generate_catalog.py` and replacing `lib/utils/gtu_catalog_data.dart`.
- A completion banner on Home is still pending; old accounts are instead shown the prefilled onboarding flow on login and may skip it.
