#!/usr/bin/env bash
# Erzeugt das Android-Projekt und ergänzt alles, was "flutter create" nicht
# mitbringt: Internet-Berechtigung, URL-/Mail-Queries, App-Name,
# Homescreen-Widget (Dateien aus android_extra/) sowie API- und Signatur-Setup.
# Wird vom GitHub-Workflow aufgerufen, solange kein android/-Ordner im
# Repository liegt.
set -euo pipefail

# Fester Test-Schlüssel: Ohne ihn erzeugt jeder Build einen neuen Schlüssel,
# und Android lehnt die neue APK als Update der alten ab. Nur für Test-APKs;
# der Play-Store-Release bekommt einen eigenen, geheimen Schlüssel.
mkdir -p "$HOME/.android"
cp tool/debug.keystore "$HOME/.android/debug.keystore"

flutter create --platforms=android --org ch.dawisoft --project-name opennews .
rm -rf test

# Homescreen-Widget: Quelltext und Ressourcen kopieren.
cp -r android_extra/. android/

# AndroidManifest.xml anpassen: INTERNET, App-Name, Widget, <queries> für
# url_launcher (https/http/mailto unter Android 11+).
python3 - <<'PY'
import sys

MANIFEST = "android/app/src/main/AndroidManifest.xml"
src = open(MANIFEST, encoding="utf-8").read()

if "android.permission.INTERNET" not in src:
    src = src.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )

src = src.replace('android:label="opennews"', 'android:label="OpenNews"', 1)

WIDGET_XML = """        <receiver android:name=".NewsWidgetProvider" android:exported="true" android:label="OpenNews">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/news_widget_info"/>
        </receiver>
        <service android:name=".NewsWidgetService" android:permission="android.permission.BIND_REMOTEVIEWS" android:exported="false"/>
    </application>"""

if "NewsWidgetProvider" not in src:
    if "</application>" not in src:
        sys.exit("FEHLER: </application> nicht im AndroidManifest.xml gefunden")
    src = src.replace("</application>", WIDGET_XML, 1)

URL_QUERIES = """        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="https"/>
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="http"/>
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="mailto"/>
        </intent>
        <intent>
            <action android:name="android.support.customtabs.action.CustomTabsService"/>
        </intent>"""

if 'CustomTabsService' not in src:
    if "</queries>" in src:
        src = src.replace("</queries>", URL_QUERIES + "\n    </queries>", 1)
    else:
        src = src.replace(
            "</manifest>",
            "    <queries>\n" + URL_QUERIES + "\n    </queries>\n</manifest>",
            1,
        )

open(MANIFEST, "w", encoding="utf-8").write(src)
PY

# Der Release-Lint stürzt in manchen Plugin-Kombinationen ab; für alle Module
# abschalten. (flutter analyze läuft separat in build.yml und release.yml.)
for f in android/build.gradle.kts android/build.gradle; do
  if [ -f "$f" ]; then
    printf '\nsubprojects {\n    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }\n}\n' >> "$f"
  fi
done

# Play-Store-Release: Signatur mit dem eigenen Upload-Schlüssel, wenn die
# Umgebungsvariable UPLOAD_KEYSTORE gesetzt ist (Workflow «Release bauen»).
# Ohne sie bleibt es beim Test-Schlüssel. Ausserdem minSdk >= 23 (für Play
# Billing Library 8+) und compileSdk/targetSdk >= 36 (Google-Play-Pflicht).
python3 - <<'PY'
import os, re, sys

KTS_SIGN = """// OPENNEWS_UPLOAD_SIGNING
            signingConfig = if (System.getenv("UPLOAD_KEYSTORE") != null) {
                signingConfigs.create("upload") {
                    storeFile = file(System.getenv("UPLOAD_KEYSTORE"))
                    storePassword = System.getenv("UPLOAD_STORE_PASSWORD")
                    keyAlias = System.getenv("UPLOAD_KEY_ALIAS")
                    keyPassword = System.getenv("UPLOAD_KEY_PASSWORD")
                }
            } else {
                signingConfigs.getByName("debug")
            }"""
GROOVY_SIGN = """// OPENNEWS_UPLOAD_SIGNING
            signingConfig System.getenv("UPLOAD_KEYSTORE") ? signingConfigs.create("upload") {
                storeFile file(System.getenv("UPLOAD_KEYSTORE"))
                storePassword System.getenv("UPLOAD_STORE_PASSWORD")
                keyAlias System.getenv("UPLOAD_KEY_ALIAS")
                keyPassword System.getenv("UPLOAD_KEY_PASSWORD")
            } : signingConfigs.debug"""

for path in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    if not os.path.exists(path):
        continue
    src = open(path, encoding="utf-8").read()
    kts = path.endswith(".kts")
    sign = re.compile(r'signingConfig\s*=?\s*signingConfigs\.(getByName\("debug"\)|debug)')
    if sign.search(src):
        src = sign.sub(lambda m: KTS_SIGN if kts else GROOVY_SIGN, src, count=1)
    else:
        print("WARNUNG: Signatur-Stelle in %s nicht gefunden" % path, file=sys.stderr)
    for key, floor in (("minSdk", 23), ("compileSdk", 36), ("targetSdk", 36)):
        pat = re.compile(r'(%s\s*=?\s*)flutter\.%sVersion' % (key, key))
        if kts:
            src = pat.sub(lambda m, k=key, fl=floor: "%smaxOf(flutter.%sVersion, %d)" % (m.group(1), k, fl), src)
        else:
            src = pat.sub(lambda m, k=key, fl=floor: "%sMath.max(flutter.%sVersion, %d)" % (m.group(1), k, fl), src)
    open(path, "w", encoding="utf-8").write(src)
    print("--- %s ---" % path)
    print(src)
PY

echo "--- AndroidManifest.xml ---"
cat android/app/src/main/AndroidManifest.xml
