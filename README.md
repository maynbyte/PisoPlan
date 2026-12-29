# PisoPlan 1.1

An offline Android expense tracker built with Flutter 3.35.7 and Dart 3.9. Android 8.0 or later is required. The Java platform channel handles private SQLite storage, Android documents, notifications and alarm scheduling. The app does not request Internet access.

## Updating from 1.0

Save a JSON backup in **More** before updating. An in-place update needs the original signing key, the same application ID (`ph.pisoplan.app`) and a higher version code. With that update, PisoPlan reads the old `piso/data` preference when there is no SQLite record, validates it and commits it to SQLite before removing the old copy. If the read fails, the app offers a retry instead of starting an empty ledger. The v1 backup format and integer centavo amounts are unchanged.

Preview APKs use a local debug signing key that can differ between builds. If the signing identity differs, export and verify your backup **before** uninstalling the old app. Uninstalling erases local records. Install the new build and use **More → Restore a backup** to import the saved JSON.

## First use

1. Open **Budgets** and choose a category, or create one. Enter the amount you want to set aside each month.
2. Turn on **Monthly reminder**. Choose a day and time and save. Allow notifications when prompted. Tap the bell to review upcoming reminders and send a test notification.
3. Use **+** to record each expense. Select the payment source, or enter a bank or wallet nickname. No bank connection is needed.
4. Tap an expense to edit or delete it. Use **History** for search, payment source filters and category totals. The month selector opens past months.
5. Choose **More → Save a backup** before clearing storage, changing phones or uninstalling. Store the JSON in a private location. **Restore a backup** replaces the current records after confirmation.

## Behavior and limits

- Budgets start in the current calendar month and carry forward until edited or removed. Changes leave past months intact. Entering expenses is manual. Reminders do not initiate transfers, add expenses, or pay bills.
- Remaining funds equal the sum of allocations minus all logged expenses, including expenses without an allocation. Each category also shows its own balance. Amounts are stored as integer centavos.
- Reminders use the device time zone. On a short month, a day beyond the end of that month becomes the last day. Android can delay reminders. Force-stopping the app can stop scheduling until the next launch. Reopen the app after a force stop.
- A private SQLite database holds the records locally. The portable JSON backup is unencrypted. The app limits the complete JSON record to 12 MB. Use nicknames for payment sources. Do not enter account numbers, passwords or PINs.
- The app asks only for notifications and permission to receive system boot events. The Android file picker handles backup files.

## Build and test

Use Flutter 3.35.7, JDK 21, Android SDK platform 35, build tools 35.0.0, NDK 27.0.12077973 and CMake 3.22.1. The Gradle wrapper and Flutter dependencies match Lutong Bahay. PisoPlan retains API 26 as its minimum for the reminder receiver.

```sh
flutter pub get
dart analyze lib test
flutter test --no-pub
mkdir -p build/schedule
javac -d build/schedule android/app/src/main/java/ph/pisoplan/app/Schedule.java tests/ScheduleTest.java
java -cp build/schedule ScheduleTest
flutter build apk --release --no-pub
```

The APK is at `build/app/outputs/flutter-apk/app-release.apk`. For production signing, set `PISOPLAN_KEYSTORE` to the absolute path to the original keystore and provide `PISOPLAN_ALIAS`, `PISOPLAN_STORE_PASSWORD` and `PISOPLAN_KEY_PASSWORD` in the environment. Otherwise the local build uses a debug key.

GitHub Actions checks pull requests and pushes to main and the migration branch. The preview artifact contains `pisoplan.apk`. Tags beginning with `v` require the base64-encoded original keystore as `PISOPLAN_KEYSTORE_BASE64` and the three signing secrets listed above. Only tagged builds publish a release. Never commit signing keys, passwords or financial records.

## Android verification before release

1. Use sample data on a test device. In 1.0, save an expense, custom source, monthly plan and reminder. Export a JSON backup.
2. Install the same-key update without clearing data. Verify the totals, previous months and next reminder. Edit an expense, restart twice and confirm that the old preference does not replace the edit.
3. Test notification permission denial and re-enabling. Try a test notification, then a scheduled one. Tap it with the app closed and open. Both should open Budgets. Verify rescheduling after reboot and a time zone change.
4. Export, cancel a restore, reject an invalid file and restore the original backup. Verify category totals, wallet names and reminder settings. Test a backup larger than a single SQLite cursor window.
