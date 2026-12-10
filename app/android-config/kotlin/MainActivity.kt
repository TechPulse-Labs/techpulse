package com.techpulse.techpulse

import android.app.LocaleManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.LocaleList
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * TechPulse platform köprüsü ("techpulse/platform"):
 *  - Paylaşılan haber bağlantıları (techpulse://h/<kimlik> ve https://…/techpulse/h/<kimlik>) uygulamayı açınca
 *    bağlantı Flutter'a iletilir (getInitialLink ve onLink).
 *  - share: metni WhatsApp, Instagram, Telegram, SMS ya da Android'in paylaşım penceresiyle gönderir.
 *
 * Uygulamanın dili Türkçedir: Android 13 ve sonrasında uygulama dili (per-app language) Türkçeye ayarlanır; telefonun
 * dili İngilizce olsa da sistem bu uygulamayı, bildirimleri de dahil, Türkçe sayar. Flutter tarafında da dil Türkçeye
 * sabittir (app.dart).
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        keepTurkish()
    }

    private fun keepTurkish() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        try {
            val manager = getSystemService(LocaleManager::class.java) ?: return
            if (manager.applicationLocales.toLanguageTags() != TURKISH) {
                manager.applicationLocales = LocaleList.forLanguageTags(TURKISH)
            }
        } catch (e: Exception) {
            // Dil ayarlanamazsa uygulama yine açılır; Flutter tarafındaki metinler zaten Türkçedir.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialLink = linkOf(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "techpulse/platform").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLink" -> {
                        result.success(initialLink)
                        initialLink = null
                    }
                    "share" -> result.success(
                        share(call.argument<String>("target") ?: "system", call.argument<String>("text") ?: ""),
                    )
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        linkOf(intent)?.let { channel?.invokeMethod("onLink", it) }
    }

    private fun linkOf(intent: Intent?): String? =
        if (intent?.action == Intent.ACTION_VIEW) intent.dataString else null

    private fun share(target: String, text: String): Boolean {
        if (text.isBlank()) return false
        return try {
            when (target) {
                "sms" -> {
                    val sms = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:")).putExtra("sms_body", text)
                    startActivity(sms)
                    true
                }
                "system" -> {
                    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
                    startActivity(Intent.createChooser(send, "Paylaş"))
                    true
                }
                else -> packagesFor(target).any { pkg ->
                    try {
                        startActivity(
                            Intent(Intent.ACTION_SEND)
                                .setType("text/plain")
                                .setPackage(pkg)
                                .putExtra(Intent.EXTRA_TEXT, text),
                        )
                        true
                    } catch (e: ActivityNotFoundException) {
                        false
                    }
                }
            }
        } catch (e: Exception) {
            false
        }
    }

    private fun packagesFor(target: String): List<String> = when (target) {
        "whatsapp" -> listOf("com.whatsapp", "com.whatsapp.w4b")
        "instagram" -> listOf("com.instagram.android")
        "telegram" -> listOf("org.telegram.messenger", "org.telegram.messenger.web", "org.thunderdog.challegram")
        else -> emptyList()
    }

    private companion object {
        const val TURKISH = "tr-TR"
    }
}
