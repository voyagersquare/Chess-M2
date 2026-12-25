package com.voyagersquare.chess_m2

import android.content.Context
import android.speech.tts.TextToSpeech
import java.util.Locale

/**
 * Zero-dependency native Android TextToSpeech helper for blind & low-vision chess play.
 * Automatically picks the requested language locale (HR, EN, SR, DE, FR, IT, ES, RU, CS, PL, HI, ZH).
 */
class TtsManager(context: Context) : TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = TextToSpeech(context.applicationContext, this)
    private var ready = false
    private var currentLang = "hr"

    override fun onInit(status: Int) {
        ready = (status == TextToSpeech.SUCCESS)
        if (ready) {
            applyLanguage(currentLang)
            tts?.setSpeechRate(0.95f)
        }
    }

    private fun applyLanguage(code: String) {
        currentLang = code
        val engine = tts ?: return
        if (!ready) return
        val locale = when (code) {
            "hr" -> Locale("hr", "HR")
            "sr" -> Locale("sr", "RS")
            "de" -> Locale.GERMAN
            "fr" -> Locale.FRENCH
            "it" -> Locale.ITALIAN
            "es" -> Locale("es", "ES")
            "ru" -> Locale("ru", "RU")
            "cs" -> Locale("cs", "CZ")
            "pl" -> Locale("pl", "PL")
            "hi" -> Locale("hi", "IN")
            "zh" -> Locale.SIMPLIFIED_CHINESE
            else -> Locale.ENGLISH
        }
        val res = engine.setLanguage(locale)
        if (res == TextToSpeech.LANG_MISSING_DATA || res == TextToSpeech.LANG_NOT_SUPPORTED) {
            engine.setLanguage(Locale.ENGLISH)
        }
    }

    fun speak(text: String, langCode: String, flush: Boolean = true) {
        val engine = tts ?: return
        if (!ready || text.isBlank()) return
        if (langCode != currentLang) {
            applyLanguage(langCode)
        }
        val mode = if (flush) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
        engine.speak(text, mode, null, "chess_m2_tts_${System.nanoTime()}")
    }

    fun stop() {
        try {
            tts?.stop()
        } catch (_: Throwable) {
        }
    }

    fun release() {
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Throwable) {
        }
        tts = null
    }
}
