# Butler's Book spec v1

As of 2026-12-05. The living version of this spec is a Claude Doc; this copy is kept with the code.

## Overview

Butler's Book v1 is an Android app that keeps one household's recurring tasks, inventory and reference documents on the phone, with no account or cloud needed.

**In v1:** recurring tasks and reminders, a month-by-month home screen, detailed task pages, rooms and storage locations, photo inventory items with readable IDs and QR labels, and a searchable reference binder.

**Deferred:** AI import of photos into entries (using Claude), sharing with an iPhone, the house blueprint view, and Play Store release. The data model leaves room for each so nothing needs rebuilding later.

## Tech choice

| Piece | Choice | Why |
| --- | --- | --- |
| App framework | Flutter (Dart) | One codebase for Android now and iPhone later |
| Storage | SQLite on the phone (Drift library) | Offline, fast full-text search, easy to back up |
| Photos and documents | Files in the app's folder, linked from records | Attachments stay with their task, item or binder entry |
| Reminders | Android local notifications | No server needed |
| QR | Generate and scan on the phone | Labels print from a PDF sheet |
| Install | APK loaded directly onto the phone | Free; no Play Store account needed yet |
| Backup | Export and import a single backup file | Protects data before cloud sync exists |

## Screens

Five bottom tabs (This Month, Tasks, Binder, Inventory, Search), with detail pages opening from each.

- **Tasks (home):** month picker and tasks due that month, grouped by week. Overdue pinned to top. Tick to mark done.
- **Task page:** instructions, buying info (product, store, price, link), related binder documents and items, running notes, attachments, completion history.
- **Inventory:** rooms → storage locations → items. Item page shows photos, ID, location, notes, documents, print QR label.
- **Binder:** reference entries (manuals, warranties, recipes, how-tos) by category, with text, photos and files.
- **Search:** one box across tasks, items and binder entries, including notes.
- **Scan:** QR button on Inventory opens the camera and jumps to the item.
- **Settings:** backup/restore, reminder time, label sheet format.

## Data model

| Record | Key fields | Links to |
| --- | --- | --- |
| Task | title, instructions, buying info, category, recurrence rule, next due date, reminder offset, active/archived | Items, binder entries, attachments, notes, completions |
| Completion | date done, who, note, optional photo | One task |
| Note | text, timestamp | One task, item or binder entry |
| Attachment | file path, type (photo, PDF, other), caption | One task, item or binder entry |
| Room | name, floor, sort order, future blueprint position | Storage locations |
| Storage location | name, short code | One room; items |
| Item | readable ID, name, quantity, purchase date, price, warranty end, notes, future blueprint position | One storage location; photos, documents, tasks |
| Binder entry | title, category, body text, source (typed, scanned, imported) | Attachments, tasks, items |

Every record has created/updated timestamps and a hidden UUID to allow future sync.

## Recurrence and reminders

- **Fixed schedule:** every N days/weeks/months/years; specific weekdays; day of month (e.g. 1st, last Saturday); certain months only.
- **After completion:** due N days/weeks/months after last done.
- **One-off:** single due date.
- Done records a completion and advances the due date. Skip advances without a completion.
- Reminders at a chosen time, on the due date or N days before. Optional daily summary.
- Month view shows each future occurrence.

## Inventory IDs and QR labels

- Item ID = room code + number, e.g. `KIT-014`; stable if the item moves. Locations get IDs like `KIT-L03`.
- QR encodes `butlersbook://item/KIT-014`.
- Labels print as a PDF sheet for common label paper, with QR, ID and name; single or batch per room/location.

## Build milestones

1. Tasks core: tasks, recurrence, month home screen, done + history, reminders.
2. Task pages in full: buying info, notes, attachments, backup/restore.
3. Inventory: rooms, locations, items with photos, IDs, QR print and scan.
4. Binder and search: binder entries, cross-links, search across everything.

## Household details

- **Phone:** Samsung Galaxy Z Fold 8. Two-pane layout on the open inner screen (list left, detail right); single column on the cover screen.
- **Reminders:** other household members must get reminders too, so tasks get an assignee. For now the app texts the assigned person from John's phone when a task is due, with email as a fallback; a shared app can come later.
- **Labels:** no label printer yet. Print on standard sticker sheets from a regular printer; a label printer can be added later.
- **Starter rooms** (codes editable; more rooms will be added):

| Room | Code |
| --- | --- |
| Kitchen | KIT |
| Dining room | DIN |
| Sun room | SUN |
| Craft room | CRA |
| Den | DEN |
| Piano room | PIA |
| Main bathroom | BTH |
| Laundry room | LAU |
| Master bedroom | MBR |
| Master bathroom | MBT |
