# PisoPlan 1.0

A personal, offline Android expense tracker for Philippine pesos. It runs on Android 8.0 or newer with a current Android System WebView. The APK contains a bundled HTML/CSS/JavaScript interface and a Java Android activity, local storage, and reminder receiver. No Internet permission or external JavaScript dependencies are used.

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
- Android private preferences hold records locally. The portable JSON backup is unencrypted. The app limits the complete JSON record to 12 MB. Use nicknames for payment sources. Do not enter account numbers, passwords or PINs.
- The app asks only for notifications and permission to receive system boot events. The Android file picker handles backup files.

## Build from source on Linux or WSL

Install JDK 17 or 21, zip, Android SDK platform 35 and build-tools 35.0.0. Set ANDROID_HOME to your SDK directory. From this directory run the following in Bash. Create a new key only on the first build. Keep your key and password private and retain them for future builds.

```bash
export PATH="$ANDROID_HOME/build-tools/35.0.0:$PATH"
export SIGN_KEY="$HOME/pisoplan-personal.p12"
read -rs -p "Keystore password " KEYPASS
export KEYPASS
if [ ! -e "$SIGN_KEY" ]; then
  keytool -genkeypair -keystore "$SIGN_KEY" -alias piso -keyalg RSA -keysize 3072 -validity 11000 -storepass:env KEYPASS -dname "CN=PisoPlan"
fi
bash build.sh
unset KEYPASS
```

The output is `build/PisoPlan.apk`. For the Eclipse compiler, set ECJ to the path of ecj-3.38.0.jar. The script uses javac by default. The private signing key used for the supplied personal APK is excluded. A differently signed build cannot update that APK in place. Save a backup and check that the file exists before uninstalling, then install your build and restore the backup.

## Verification

Run these from the source directory. The browser test requires Python Playwright with Chromium installed. Set CHROME to a Chromium executable if necessary. It uses an isolated profile and creates sample screenshots in the working directory.

```bash
mkdir -p checks
javac -d checks src/ph/pisoplan/app/Schedule.java tests/ScheduleTest.java
java -cp checks ScheduleTest
python3 tests/interface.py
```

To check on a test device, enable notifications, try the test notification, and schedule a reminder for later today. Check the category and amount on delivery. Reopen the app to confirm the next occurrence. Test with a sample expense and a backup before entering personal data.
