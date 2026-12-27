#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${ANDROID_JAR:=$ANDROID_HOME/platforms/android-35/android.jar}"
: "${SIGN_KEY:?Provide a private keystore path}"
: "${KEYPASS:?Provide the keystore password}"
export KEYPASS
rm -rf build
mkdir -p build/{gen,classes}
aapt2 compile --dir res -o build/res.zip
aapt2 link -I "$ANDROID_JAR" --manifest AndroidManifest.xml -A assets --java build/gen -o build/base.apk build/res.zip
if [ -n "${ECJ:-}" ]; then
  java -jar "$ECJ" -proc:none -nowarn -1.8 -encoding UTF-8 -classpath "$ANDROID_JAR" -d build/classes $(find src build/gen -name '*.java')
else
  javac -source 8 -target 8 -encoding UTF-8 -classpath "$ANDROID_JAR" -d build/classes $(find src build/gen -name '*.java')
fi
d8 --min-api 26 --lib "$ANDROID_JAR" --output build $(find build/classes -name '*.class')
(cd build && zip -q base.apk classes.dex)
zipalign -f 4 build/base.apk build/aligned.apk
apksigner sign --ks "$SIGN_KEY" --ks-pass env:KEYPASS --out build/PisoPlan.apk build/aligned.apk
apksigner verify --verbose build/PisoPlan.apk
