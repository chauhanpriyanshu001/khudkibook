# Contribution System — Web + App Guide

This document is written for implementing the **Student Contribution System** in the **mobile app** (and keeping only the contribution upload flow minimal on web, or redirecting to app).

## Goal
Allow students to upload GTU study material (Notes, Practicals, PYQs, Paper Solutions) as PDF. Approved contributions earn points/badges and appear on subject pages. Redemptions for rewards are handled via the system.

## User Flow (App)
1. **Sign in/Sign up** (Firebase Auth) — Google/Email. Must have verified email for upload.
2. **Upload**: Select branch → semester → subject (from catalog), choose type (notes/practical/pyq/paper-solution), add title/year/description, pick PDF (max 20MB), accept rights/DMCA, submit.
3. **Track**: "My Contributions" shows pending/approved/rejected with rejection notes.
4. **Earn**: On approval get points + possible badges (first contribution, 5+, 25+, subject pioneer).
5. **Redeem**: Browse rewards, request redemption (if enough points). Track status (requested/fulfilled/rejected).
6. **Profile**: Points, badges, contribution count.

## Firebase Schema
Collections:
- `users/{uid}`: `displayName`, `email`, `username`, `college`, `branch`, `semester`, `points`, `contributionsCount`, `badges[]`, `createdAt`, `lastLoginAt`
- `contributions/{id}`: `uid`, `displayName`, `email`, `college`, `subjectCode`, `subjectName`, `branch`, `sem`, `type`, `title`, `year`, `description`, `filePath`, `fileName`, `fileSize`, `storagePath`, `status` ('pending'|'approved'|'rejected'), `submittedAt`, `reviewedAt`, `reviewedBy`, `rejectionNote`, `pointsAwarded`, `downloadUrl`
- `pointTransactions/{id}`: `uid`, `type` ('earned'|'redeemed'|'adjust'), `amount`, `reason`, `refId`, `adminId`, `createdAt`
- `rewards/{id}`: `title`, `description`, `type` ('digital'|'sponsor'), `cost`, `stock`, `active`, `createdAt`
- `redemptionRequests/{id}`: `uid`, `displayName`, `rewardId`, `rewardTitle`, `cost`, `status` ('requested'|'fulfilled'|'rejected'), `note`, `adminNote`, `requestedAt`, `handledAt`, `handledBy`

Storage:
- `contributions/{uid}/{timestamp}_{safeFileName}` — PDF only, 20MB max, owner-only writes.

## Points & Badges
- Approved upload: **+20 points** (`ContributionsService.pointsPerUpload`).
- Redeeming a reward spends the points at request time; a rejected redemption gives them back.
- Badges live on `users/{uid}.badges[]`:
  | id | title | how it is won |
  |----|-------|---------------|
  | `first_upload` | First Contribution | first approved upload |
  | `rising_star` | Rising Star | 5 approved uploads |
  | `champion` | Champion | 25 approved uploads |
  | `subject_pioneer` | Subject Pioneer | first approved upload for a subject |
  | `century` | Century | 100 points collected |
  | `scholar` | Scholar | 500 points collected |

## Rewards
- The `rewards` collection is the source of truth. When it is empty the app falls back to `Reward.catalogue`, so the tab is never empty.
- A reward can only be requested when the student has at least `cost` points and the reward is `active` and in `stock`.
- Admins fulfil or turn down the request from the review screen; a turn-down refunds the points.

## App Surface
- `lib/screens/home/home_screen.dart` — sixth tab **Contribute** (index 4).
- `lib/screens/contributions/contributions_screen.dart` — Uploads · Rewards · Badges, points header, upload action.
- `lib/screens/contributions/contribution_upload_screen.dart` — the upload flow (semester chips, subject picker, type chips, PDF picker, rights checkbox).
- `lib/screens/contributions/contribution_review_screen.dart` — admin queue for uploads and redemption requests.
- `lib/screens/contributions/contribution_widgets.dart` — points header, contribution card, status pill, badge tile, reward card, redemption tile.
- `lib/services/contributions_service.dart` — Firestore + Storage implementation of `ContributionsRepository`.
- `lib/models/contribution.dart`, `lib/models/contribution_badge.dart`, `lib/models/reward.dart` — the models.

## Rules
- `firestore.rules`: students may create their own contribution, read their own uploads, and read active rewards. Only admins review uploads and handle redemptions. Users may lower their own `points` (spend) but never raise them, and cannot touch `isAdmin`, `badges` or `contributionsCount`.
- `storage.rules`: uploads are PDF, 20MB max, owner-only writes.
