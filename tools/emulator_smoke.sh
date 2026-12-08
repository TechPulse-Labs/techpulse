#!/usr/bin/env bash
# Android emülatöründe yayın APK'sını kurar; açılış ekranını, tanıtımı ve tercih ekranını geçer, dört sekmeyi, haber
# ayrıntısını, paylaşım penceresini, alan sayfasını ve paylaşılan bağlantıyla haber açmayı gezer, ekran görüntüsü alır
# ve uygulama çöktü mü diye sistem kayıtlarını (logcat) kontrol eder.
# Kullanım: bash tools/emulator_smoke.sh TechPulse.apk cikti-klasoru
set -euo pipefail

APK="$1"
OUT="$2"
PKG="com.techpulse.techpulse"
mkdir -p "$OUT"

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done'
adb shell settings put global hide_error_dialogs 1 || true
sleep 20 # açılıştan sonra sistem uygulamalarının yerleşmesini bekle
adb install -r "$APK"
adb logcat -c
# Sistem kayıtları test boyunca dosyaya akar; emülatör beklenmedik biçimde kapanırsa son kayıtlar elde kalır.
adb logcat -v time > "$OUT/logcat-akis.txt" 2>/dev/null &
LOGCAT_PID=$!
on_exit() {
  local code=$?
  kill "$LOGCAT_PID" 2> /dev/null || true
  if [ "$code" -ne 0 ]; then
    echo "--- son sistem kayıtları (uygulama ve grafik) ---"
    grep -E "techpulse|flutter|FATAL|AndroidRuntime|Impeller|vulkan|Vulkan|lowmemory|ActivityManager: (Kill|Process)" "$OUT/logcat-akis.txt" | tail -60 || true
  fi
}
trap on_exit EXIT

# Emülatörde bazen sistemin kendi uygulamaları (ör. Pixel Launcher) "yanıt vermiyor" penceresi açar ve
# dokunuşları yutar. Böyle bir pencere varsa "Wait" ile kapatılır; uygulamamızla ilgisi yoktur.
dismiss_system_dialog() {
  local xml
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || return 0
  xml=$(adb shell cat /sdcard/ui.xml | tr -d '\r')
  if grep -q "responding" <<< "$xml"; then
    local b
    b=$(grep -o '<node [^>]*text="Wait"[^>]*>' <<< "$xml" | head -1 | grep -o 'bounds="[^"]*"' || true)
    if [ -n "$b" ]; then
      local nums x1 y1 x2 y2
      nums=$(echo "$b" | grep -o '[0-9]\+' | tr '\n' ' ')
      read -r x1 y1 x2 y2 <<< "$nums"
      adb shell input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))
    else
      adb shell input keyevent 4
    fi
    echo "sistem penceresi kapatıldı"
    sleep 2
  fi
}

shot() {
  sleep "$2"
  dismiss_system_dialog
  adb exec-out screencap -p > "$OUT/$1.png"
  echo "ekran görüntüsü: $1"
}
tap() { adb shell input tap "$1" "$2"; }

read -r W H < <(adb shell wm size | tr -d '\r' | awk -F'[ x]' '/Physical/ {print $3, $4}')
echo "ekran: ${W}x${H}"
NAV_Y=$((H * 2250 / 2400))
# Alt menüde dört sekme var: Akış, Keşfet, Kaydedilen, Ayarlar.
col() { echo $((W * (2 * $1 + 1) / 8)); }

# Ekrandaki yazıyı erişilebilirlik ağacında (uiautomator) bulup ortasına dokunur; bulamazsa verilen koordinata dokunur.
# Dördüncü değer "tam" ise yalnızca etiketi tam olarak bu yazı olan öğe aranır (ör. haber metnindeki "Paylaşılan" eşleşmez).
tap_text() {
  local text="$1" fx="$2" fy="$3" mode="${4:-}" bounds="" pattern
  if [ "$mode" = "tam" ]; then
    pattern="<node [^>]*=\"${text}\"[^>]*>"
  else
    pattern="<node [^>]*=\"[^\"]*${text}[^\"]*\"[^>]*>"
  fi
  dismiss_system_dialog
  if adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; then
    bounds=$(adb shell cat /sdcard/ui.xml | tr -d '\r' | grep -o "$pattern" | head -1 \
      | grep -o 'bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"' | head -1 || true)
  fi
  if [ -n "$bounds" ]; then
    local nums
    nums=$(echo "$bounds" | grep -o '[0-9]\+' | tr '\n' ' ')
    read -r x1 y1 x2 y2 <<< "$nums" # (here-string satır sonu ekler; read hata kodu döndürmez)
    tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))
    echo "dokunuldu: $text"
  else
    tap "$fx" "$fy"
    echo "yedek koordinata dokunuldu: $text"
  fi
}
swipe_up() { dismiss_system_dialog; adb shell input swipe $((W / 2)) $((H * 72 / 100)) $((W / 2)) $((H * 38 / 100)) 900; sleep 1; }

adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > /dev/null
shot 00_acilis_ekrani 2
shot 01_tanitim 13

tap_text "Anladım" $((W / 2)) $((H * 2280 / 2400))
shot 02_tercihler 4
tap_text "Yapay Zekâ" $((W * 25 / 100)) $((H * 700 / 2400))
tap_text "Siber Güvenlik" $((W * 55 / 100)) $((H * 700 / 2400))
shot 02b_tercihler_secili 1
tap_text "Kaydet ve Başla" $((W / 2)) $((H * 2280 / 2400))
sleep 3
# Android 13 ve sonrasında bildirim izni sorulur (API 28'de sorulmaz).
# (Çıktı önce değişkene alınır: "pipefail" açıkken "komut | grep -q" ilk eşleşmede okumayı bırakır, yazan komut
# SIGPIPE ile biter ve koşul eşleşme olduğu hâlde yanlış sonuç verebilir.)
if adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 \
  && ui=$(adb shell cat /sdcard/ui.xml) && grep -q 'text="Allow"' <<< "$ui"; then
  tap_text "Allow" $((W / 2)) $((H * 1500 / 2400)) tam
fi
shot 03_akis 9

# İlk haber kartının ayrıntısı. (Not: Emülatörün yazılım tabanlı grafik sürücüsü, çok sayıda görselin
# hızla kaydırıldığı uzun listelerde kendisi çökebiliyor; bu yüzden ana sayfa listesi burada kaydırılmaz.)
tap $((W / 2)) $((H * 800 / 2400))
shot 04_haber_detayi 6
swipe_up
shot 05_ozet_ve_arka_plan 3
tap_text "Paylaş" $((W * 69 / 100)) $((H * 130 / 2400)) tam
shot 06_paylasim 3
adb shell input keyevent 4
sleep 2
adb shell input keyevent 4
sleep 3

tap_text "Keşfet" "$(col 1)" "$NAV_Y"
shot 07_kesfet 6
tap_text "Yapay Zekâ" $((W * 27 / 100)) $((H * 900 / 2400))
shot 08_alan_sayfasi_tumu 4
tap_text "Modeller" $((W * 35 / 100)) $((H * 350 / 2400))
shot 09_alan_modeller 4
adb shell input keyevent 4
sleep 2

tap_text "Kaydedilen" "$(col 2)" "$NAV_Y"
shot 10_kaydedilen 4

tap_text "Ayarlar" "$(col 3)" "$NAV_Y"
shot 11_ayarlar 4
tap_text "Okuma geçmişi" $((W / 2)) $((H * 1500 / 2400))
shot 12_okuma_gecmisi 3
adb shell input keyevent 4
sleep 2

tap_text "Akış" "$(col 0)" "$NAV_Y"
sleep 2

# Paylaşılan bağlantı: uygulama açıkken bağlantı gelince açılış ekranından sonra haber açılır.
REPO="${GITHUB_REPOSITORY:-TechPulse-Labs/techpulse}"
OWNER="${REPO%%/*}"
SITE="https://${OWNER,,}.github.io/${REPO#*/}"
ID=$(curl -s --max-time 30 "$SITE/v1/news.json" | python3 -c '
import json, sys
items = json.load(sys.stdin)["items"]
ok = [i for i in items if not i.get("hidden") and i.get("area") and i.get("content")]
print(ok[0]["id"] if ok else "")' || true)
if [ -n "$ID" ]; then
  adb shell am start -a android.intent.action.VIEW -d "techpulse://h/$ID" "$PKG" > /dev/null
  shot 13_baglantiyla_acilan_haber 6
fi

adb logcat -d > "$OUT/logcat.txt"
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  echo "HATA: uygulama çöktü"
  grep -A 30 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -60
  exit 1
fi
if ! adb shell pidof "$PKG" > /dev/null; then
  echo "HATA: uygulama çalışmıyor"
  exit 1
fi

# Telefon bildirimleri: eklenti başlatılabildi mi (ör. bildirim simgesi APK'dan silinmişse başlatılamaz), "Yeni
# haberler" bildirim kanalı oluştu mu ve arka plan denetimi (WorkManager) kaydedildi mi?
if grep -E "Telefon bildirimleri başlatılamadı|Bildirim izni istenemedi|Bildirim gösterilemedi|Arka plan denetimi kaydedilemedi" "$OUT/logcat.txt"; then
  echo "HATA: telefon bildirimleri başlatılamadı"
  exit 1
fi
adb shell dumpsys notification | tr -d '\r' > "$OUT/bildirimler.txt"
if ! grep -q "yeni-haberler" "$OUT/bildirimler.txt"; then
  echo "HATA: \"Yeni haberler\" bildirim kanalı oluşmadı"
  grep -n -A3 "$PKG" "$OUT/bildirimler.txt" | head -20 || true
  exit 1
fi
# Kayıtlar önce dosyaya yazılır, sonra aranır: "dumpsys | grep -q" pipefail ile eşleşme olduğu hâlde başarısız
# sayılabiliyordu (grep ilk eşleşmede çıkınca dumpsys SIGPIPE alır).
adb shell dumpsys jobscheduler | tr -d '\r' > "$OUT/zamanlanmis-isler.txt"
if ! grep -q "$PKG/androidx.work" "$OUT/zamanlanmis-isler.txt"; then
  echo "HATA: arka plan bildirim denetimi (WorkManager) kaydedilmedi"
  grep -n "$PKG" "$OUT/zamanlanmis-isler.txt" | head -20 || true
  exit 1
fi
echo "Telefon bildirimleri hazır: kanal ve arka plan denetimi var."
grep -E "flutter|TechPulse" "$OUT/logcat.txt" | tail -40 || true
echo "Duman testi başarılı."
