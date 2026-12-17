# Hero of the Assignments

A Flutter app for turning course assignments into quests. Add dungeons, add
assignments as mobs, minibosses, or bosses, and mark them complete to track
progress. Dungeons and quests are saved locally on the device.

## Run

Install the Flutter SDK and set up an Android emulator or device, then run:

```sh
flutter pub get
flutter run
```

Run the automated checks with `flutter analyze` and `flutter test`.

## Code structure

- `lib/main.dart` starts the app and defines its theme.
- `lib/models.dart` defines dungeons, quests, and their XP values.
- `lib/course_store.dart` manages app state, deadlines, XP, and local saving.
- `lib/courses_screen.dart` and `lib/course_screen.dart` build the two screens.
- `lib/dialogs.dart` contains shared dialogs; `lib/app_colors.dart` holds colors.

## How it works

- The dungeons screen lists dungeons and their completed quest counts.
- Hero drawings in `assets/hero/` change at levels 1, 6, 11, 16, and 21.
- Completed quests disappear from the active list. Expand "Completed quests"
  to see them or undo completion.
- Completed mobs earn 1 XP, minibosses 2 XP, and bosses 3 XP. XP is shared
  across dungeons; the player starts at level 1 and gains a level every 5 XP.
  Undoing completion removes that quest's XP and can lower the level.
- Completing a dungeon adds a bonus of 1.5 times its completed quest XP
  (rounded up), and subtracts half its unfinished quest XP (rounded up).
  XP can be negative, but the level remains at least 1.
- Completing a dungeon locks its quests. Reopening it reverses its bonus and
  penalty and allows quests to be changed again.
- Dungeons and quests can have optional date-and-time deadlines, editable
  before expiry. Expired quests are locked in their current state. At a
  dungeon deadline it is completed, its bonus and penalty apply, and it can
  no longer be reopened.
- Deadlines use the device's local clock. They are checked while the app is
  active and on reopening or resuming; there are no background notifications.
- Each dungeon shows quests, progress, and remaining counts for each type,
  illustrated with the drawings in `assets/enemies/`.
- `CourseStore` keeps the UI updated and saves JSON using `shared_preferences`.
- Empty names are rejected. A loading error is displayed without overwriting
  unreadable saved data; failed saves are reported to the user.

Data is stored only on the current device. There is no account or cloud sync,
and dungeons and quests cannot currently be edited or deleted.
