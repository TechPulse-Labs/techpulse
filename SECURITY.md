# Güvenlik

Bir güvenlik açığı bulduysanız teşekkür ederiz. Lütfen herkese açık bir Issue açmak yerine bize özel olarak bildirin:

- Deponun **Security** sekmesinde **Report a vulnerability** düğmesiyle (GitHub'ın özel güvenlik bildirimi).

Bildiriminizi en kısa sürede inceleyip size dönüş yaparız. Düzeltme yayımlanana kadar ayrıntıları paylaşmamanızı rica ederiz.

## Kapsam

- Android uygulaması (`app/`) ve [son sürüm](https://github.com/TechPulse-Labs/techpulse/releases/latest) sayfasındaki APK dosyaları
- Veri hattı (`pipeline/`) ve GitHub Actions iş akışları
- `techpulse-labs.github.io` üzerindeki yayın

## APK'yı doğrulama

Her sürümün notlarında APK'ların SHA-256 özetleri bulunur. GitHub CLI ile dosyanın bu depoda, GitHub Actions'ta derlendiğini de doğrulayabilirsiniz:

```bash
gh attestation verify TechPulse.apk --repo TechPulse-Labs/techpulse
```

Kişisel verilerle ilgili bilgi için: [docs/GIZLILIK.md](docs/GIZLILIK.md)
