#!/usr/bin/env python3
"""`flutter create` ile oluşturulan Android/iOS klasörlerine TechPulse ayarlarını uygular.

Yaptıkları (hepsi tekrar çalıştırılabilir; ikinci çalıştırmada bir şey değiştirmez):
  * AndroidManifest.xml: INTERNET ve bildirim (POST_NOTIFICATIONS) izinleri, uygulama adı "TechPulse",
    https bağlantılarını açma sorgusu
  * build.gradle(.kts): sabit hata ayıklama anahtarıyla imzalama (güncellemeler üst üste kurulabilsin) ve
    bildirim eklentisinin istediği "core library desugaring"
  * res/: bildirim simgesi ve açılış ekranı (android-config/res klasöründen, PNG ve XML)
  * MainActivity.kt: paylaşım ve bağlantı köprüsü, uygulama dilinin Türkçeye sabitlenmesi
    (android-config/kotlin/MainActivity.kt)
  * AndroidManifest.xml: android:localeConfig (res/xml/locales_config.xml, yalnızca Türkçe)
  * AndroidManifest.xml: paylaşılan haber bağlantıları (techpulse://h/… ve https://<sahip>.github.io/<depo>/h/…),
    Flutter'ın kendi bağlantı yönlendirmesinin kapatılması, paylaşım uygulamaları için sorgular.
    Bağlantı adresi GitHub Actions'ta depodan türetilir (GITHUB_REPOSITORY); depo başka bir hesaba ya da
    kuruluşa taşınınca kendiliğinden yeni adrese geçer.
  * iOS Info.plist: görünen ad "TechPulse"

Kullanım:  python3 tools/patch_platforms.py app
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

APP_NAME = "TechPulse"


def site_parts() -> tuple[str, str]:
    """Paylaşım sayfalarının sunucusu ve yolu: GitHub Pages adresi `<sahip>.github.io/<depo>/h/`.

    GitHub Actions'ta depodan (GITHUB_REPOSITORY), yerelde varsayılan depodan türetilir. Android bağlantı
    eşleştirmesi büyük/küçük harfe duyarlı olduğu için sunucu adı küçük harfle yazılır.
    """
    repository = os.environ.get("GITHUB_REPOSITORY") or "TechPulse-Labs/techpulse"
    owner, _, repo = repository.partition("/")
    return f"{owner.lower()}.github.io", f"/{repo}/h/"


LINK_HOST, LINK_PATH = site_parts()
HTTPS_LINK = f'<data android:scheme="https" android:host="{LINK_HOST}" android:pathPrefix="{LINK_PATH}"/>'

INTERNET = '<uses-permission android:name="android.permission.INTERNET"/>'
# Android 13 ve sonrası: bildirimler telefonun ayarlarından açılabilsin (uygulama izin penceresi göstermez).
NOTIFICATIONS = '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>'

DESUGAR_KTS = '''
dependencies {
    // flutter_local_notifications için (Java 8+ zaman API'leri eski Android sürümlerinde)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Masaüstü/katlanabilir cihazlarda desugaring ile görülen çökmeye karşı (eklentinin önerisi)
    implementation("androidx.window:window:1.0.0")
    implementation("androidx.window:window-java:1.0.0")
}
'''

DESUGAR_GROOVY = '''
dependencies {
    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'
    implementation 'androidx.window:window:1.0.0'
    implementation 'androidx.window:window-java:1.0.0'
}
'''
LINK_MARKER = "<!-- TechPulse: paylaşılan haber bağlantıları -->"
LINK_FILTERS = f"""{LINK_MARKER}
            <meta-data android:name="flutter_deeplinking_enabled" android:value="false" />
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="techpulse" android:host="h"/>
            </intent-filter>
            <intent-filter android:autoVerify="true">
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                {HTTPS_LINK}
            </intent-filter>
"""
SHARE_MARKER = "<!-- TechPulse: paylaşım uygulamaları -->"
SHARE_QUERIES = f"""{SHARE_MARKER}
        <intent>
            <action android:name="android.intent.action.SEND"/>
            <data android:mimeType="text/plain"/>
        </intent>
        <intent>
            <action android:name="android.intent.action.SENDTO"/>
            <data android:scheme="smsto"/>
        </intent>
        <package android:name="com.whatsapp"/>
        <package android:name="com.whatsapp.w4b"/>
        <package android:name="com.instagram.android"/>
        <package android:name="org.telegram.messenger"/>
        <package android:name="org.telegram.messenger.web"/>
"""

HTTPS_QUERY = (
    '<intent>\n'
    '            <action android:name="android.intent.action.VIEW"/>\n'
    '            <data android:scheme="https"/>\n'
    '        </intent>'
)

SIGNING_KTS = """    signingConfigs {
        getByName("debug") {
            // Sabit anahtar: her derleme aynı imzayı taşır, yeni APK eskisinin üstüne kurulabilir.
            storeFile = file("../../android-config/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }
"""

SIGNING_GROOVY = """    signingConfigs {
        debug {
            storeFile file("../../android-config/debug.keystore")
            storePassword "android"
            keyAlias "androiddebugkey"
            keyPassword "android"
        }
    }
"""


def patch_manifest(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8")
    changes = []
    if "android.permission.INTERNET" not in text:
        text = re.sub(r"(<manifest[^>]*>)", r"\1\n    " + INTERNET, text, count=1)
        changes.append("INTERNET izni")
    if "android.permission.POST_NOTIFICATIONS" not in text:
        text = re.sub(r"(<manifest[^>]*>)", r"\1\n    " + NOTIFICATIONS, text, count=1)
        changes.append("bildirim izni")
    new_text = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', text, count=1)
    if new_text != text:
        text = new_text
        changes.append("uygulama adı")
    if HTTPS_QUERY.split("\n")[2].strip() not in text.split("<queries>")[-1]:
        if "<queries>" in text:
            text = text.replace("<queries>", "<queries>\n        " + HTTPS_QUERY, 1)
        else:
            text = text.replace("</manifest>", "    <queries>\n        " + HTTPS_QUERY + "\n    </queries>\n</manifest>", 1)
        changes.append("https sorgusu")
    if LINK_MARKER not in text:
        text, count = re.subn(r"(\n(\s*)<intent-filter>\s*\n\s*<action android:name=\"android.intent.action.MAIN\"/>)",
                              lambda m: "\n            " + LINK_FILTERS.rstrip() + m.group(1), text, count=1)
        if count != 1:
            raise SystemExit("AndroidManifest.xml içinde MAIN intent-filter bulunamadı")
        changes.append("paylaşım bağlantıları")
    # Depo taşındıysa (ya da adı değiştiyse) önceki derlemeden kalan bağlantı adresi güncellenir.
    new_text = re.sub(r'<data android:scheme="https" android:host="[^"]*" android:pathPrefix="[^"]*"/>', HTTPS_LINK, text, count=1)
    if new_text != text:
        text = new_text
        changes.append(f"paylaşım bağlantısı adresi ({LINK_HOST}{LINK_PATH})")
    # Uygulamanın dili Türkçe (Android 13+): telefonun dili İngilizce olsa da sistem uygulamayı Türkçe sayar;
    # MainActivity uygulama dilini Türkçeye ayarlar, Ayarlar → Uygulama dili listesinde yalnızca Türkçe görünür.
    if "android:localeConfig" not in text:
        text, count = re.subn(r"<application\b", '<application\n        android:localeConfig="@xml/locales_config"', text, count=1)
        if count != 1:
            raise SystemExit("AndroidManifest.xml içinde <application> bulunamadı")
        changes.append("uygulama dili (Türkçe)")
    if SHARE_MARKER not in text:
        text = text.replace("<queries>", "<queries>\n        " + SHARE_QUERIES.rstrip(), 1)
        changes.append("paylaşım sorguları")
    path.write_text(text, encoding="utf-8")
    return changes


def patch_gradle(app_dir: Path, keystore: Path) -> list[str]:
    changes = []
    android_app = app_dir / "android" / "app"
    if not keystore.exists():
        raise SystemExit(f"İmza anahtarı bulunamadı: {keystore}")
    kts = android_app / "build.gradle.kts"
    groovy = android_app / "build.gradle"
    gradle = kts if kts.exists() else groovy
    if not gradle.exists():
        raise SystemExit(f"Gradle dosyası bulunamadı: {gradle}")
    text = gradle.read_text(encoding="utf-8")
    if "debug.keystore" not in text:
        block = SIGNING_KTS if gradle.suffix == ".kts" else SIGNING_GROOVY
        text, count = re.subn(r"(\nandroid\s*\{\n)", r"\1" + block.replace("\\", "\\\\"), text, count=1)
        if count != 1:
            raise SystemExit("build.gradle içinde 'android {' bloğu bulunamadı")
        gradle.write_text(text, encoding="utf-8")
        changes.append("imzalama ayarı")
    text = gradle.read_text(encoding="utf-8")
    if "desugar_jdk_libs" not in text:
        kts_file = gradle.suffix == ".kts"
        flag = "isCoreLibraryDesugaringEnabled = true" if kts_file else "coreLibraryDesugaringEnabled true"
        text, count = re.subn(r"(compileOptions\s*\{\n)", r"\1        " + flag + "\n", text, count=1)
        if count != 1:
            raise SystemExit("build.gradle içinde 'compileOptions {' bloğu bulunamadı")
        text = text.rstrip("\n") + "\n" + (DESUGAR_KTS if kts_file else DESUGAR_GROOVY)
        gradle.write_text(text, encoding="utf-8")
        changes.append("desugaring")
    return changes


def copy_resources(app_dir: Path) -> list[str]:
    source = app_dir / "android-config" / "res"
    target = app_dir / "android" / "app" / "src" / "main" / "res"
    copied = 0
    for file in sorted(source.rglob("*")):
        if not file.is_file() or file.suffix not in (".png", ".xml"):
            continue
        dest = target / file.relative_to(source)
        dest.parent.mkdir(parents=True, exist_ok=True)
        if not dest.exists() or dest.read_bytes() != file.read_bytes():
            dest.write_bytes(file.read_bytes())
            copied += 1
    changes = ["bildirim simgesi ve açılış ekranı"] if copied else []
    activity_src = app_dir / "android-config" / "kotlin" / "MainActivity.kt"
    activity = app_dir / "android" / "app" / "src" / "main" / "kotlin" / "com" / "techpulse" / "techpulse" / "MainActivity.kt"
    if activity_src.exists() and (not activity.exists() or activity.read_bytes() != activity_src.read_bytes()):
        activity.parent.mkdir(parents=True, exist_ok=True)
        activity.write_bytes(activity_src.read_bytes())
        changes.append("MainActivity")
    return changes


def patch_ios(app_dir: Path) -> list[str]:
    plist = app_dir / "ios" / "Runner" / "Info.plist"
    if not plist.exists():
        return []
    text = plist.read_text(encoding="utf-8")
    new_text = re.sub(
        r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{APP_NAME}\g<2>", text, count=1
    )
    if new_text != text:
        plist.write_text(new_text, encoding="utf-8")
        return ["iOS görünen adı"]
    return []


def main() -> None:
    app_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "app").resolve()
    manifest = app_dir / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    if not manifest.exists():
        raise SystemExit(f"AndroidManifest.xml bulunamadı: {manifest}")
    changes = patch_manifest(manifest)
    changes += patch_gradle(app_dir, app_dir / "android-config" / "debug.keystore")
    changes += copy_resources(app_dir)
    changes += patch_ios(app_dir)
    print("Uygulanan ayarlar:", ", ".join(changes) if changes else "yok (zaten uygulanmış)")


if __name__ == "__main__":
    main()
