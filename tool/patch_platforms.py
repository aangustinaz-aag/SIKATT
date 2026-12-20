"""Menyesuaikan folder android/ dan web/ hasil `flutter create` untuk SIKATT."""
import re, shutil, pathlib, sys

R = pathlib.Path(__file__).resolve().parent.parent

def sub(path, pattern, repl, count=1, required=True):
    p = R / path
    s = p.read_text()
    n = re.subn(pattern, repl, s, count=count, flags=re.S)
    if n[1] == 0 and required:
        sys.exit(f"patch gagal: {path} :: {pattern}")
    p.write_text(n[0])

# --- Android manifest ---
man = "android/app/src/main/AndroidManifest.xml"
perms = """    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
"""
s = (R / man).read_text()
if "android.permission.CAMERA" not in s:
    s = s.replace("<application", perms + "    <application", 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="SIKATT"', s, count=1)
(R / man).write_text(s)

# --- Gradle (Kotlin DSL) ---
g = "android/app/build.gradle.kts"
if not (R / g).exists():
    sys.exit("android/app/build.gradle.kts tidak ditemukan (template Flutter berubah)")
s = (R / g).read_text()
if "keystoreProperties" not in s:
    s = "import java.util.Properties\nimport java.io.FileInputStream\n\n" + s
    s = s.replace("android {", """val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {""", 1)
    s = re.sub(r"minSdk = [^\n]+", "minSdk = 23", s, count=1)
    s = s.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    s = s.replace("    buildTypes {", """    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {""", 1)
    s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                  'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', 1)
    s = s.replace("    buildTypes {", "    lint {\n        checkReleaseBuilds = false\n    }\n\n    buildTypes {", 1)
    s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    (R / g).write_text(s)
for k in ["isCoreLibraryDesugaringEnabled", "minSdk = 23", 'getByName("release")']:
    if k not in (R / g).read_text():
        sys.exit(f"patch gradle gagal: {k}")

# --- Ikon ---
res = R / "android/app/src/main/res"
for d in (R / "branding/android").iterdir():
    shutil.copy(d / "ic_launcher.png", res / d.name / "ic_launcher.png")
shutil.copy(R / "branding/web/favicon.png", R / "web/favicon.png")
for f in (R / "branding/web/icons").iterdir():
    shutil.copy(f, R / "web/icons" / f.name)

# --- Web ---
w = R / "web/index.html"
s = w.read_text()
s = re.sub(r"<title>.*?</title>", "<title>SIKATT</title>", s, count=1, flags=re.S)
s = re.sub(r'<meta name="description" content="[^"]*">', '<meta name="description" content="Sistem Inspeksi Kebersihan dan Kesehatan Tempat Tinggal">', s, count=1)
w.write_text(s)
m = R / "web/manifest.json"
s = m.read_text().replace('"name": "sikatt"', '"name": "SIKATT"').replace('"short_name": "sikatt"', '"short_name": "SIKATT"')
s = re.sub(r'"background_color": "[^"]*"', '"background_color": "#134E4A"', s)
s = re.sub(r'"theme_color": "[^"]*"', '"theme_color": "#134E4A"', s)
m.write_text(s)
print("patch platform OK")
