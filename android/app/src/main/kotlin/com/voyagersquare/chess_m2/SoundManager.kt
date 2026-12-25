package com.voyagersquare.chess_m2

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin
import kotlin.random.Random

/**
 * Low-latency offline synthesized chess sound effects via Android SoundPool.
 * Generates crisp wooden/glass WAV files in cacheDir once — zero external audio dependencies.
 */
class SoundManager(private val context: Context) {
    private val sampleRate = 22050
    private val sounds = mutableMapOf<String, Int>()
    private val loadedIds = mutableSetOf<Int>()
    private val soundPool: SoundPool

    init {
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        soundPool = SoundPool.Builder()
            .setMaxStreams(6)
            .setAudioAttributes(attrs)
            .build()
        soundPool.setOnLoadCompleteListener { _, sampleId, status ->
            if (status == 0) {
                loadedIds.add(sampleId)
            }
        }
        Thread { initSounds() }.apply {
            isDaemon = true
            name = "chess-sounds-init"
            start()
        }
    }

    private fun initSounds() {
        val dir = File(context.cacheDir, "chess_sfx_v1").apply { mkdirs() }
        val specs: Map<String, () -> ShortArray> = mapOf(
            "move" to { synthWoodTap(freq = 240.0, decay = 38.0, durationMs = 70, noiseAmt = 0.28) },
            "capture" to { synthCapture() },
            "check" to { synthCheck() },
            "castle" to { synthCastle() },
            "promote" to { synthPromote() },
            "blunder" to { synthBlunder() },
            "puzzle_ok" to { synthPuzzleOk() },
            "puzzle_fail" to { synthPuzzleFail() },
            "game_start" to { synthGameStart() },
            "game_end" to { synthGameEnd() },
            "low_time" to { synthTick() }
        )

        for ((key, generator) in specs) {
            try {
                val f = File(dir, "$key.wav")
                if (!f.exists() || f.length() < 100L) {
                    writeWav(f, generator())
                }
                val id = soundPool.load(f.absolutePath, 1)
                sounds[key] = id
            } catch (_: Throwable) {
            }
        }
    }

    fun play(name: String, volume: Float = 0.85f) {
        val id = sounds[name] ?: return
        if (!loadedIds.contains(id)) return
        val v = volume.coerceIn(0f, 1f)
        soundPool.play(id, v, v, 1, 0, 1.0f)
    }

    fun release() {
        try {
            soundPool.release()
        } catch (_: Throwable) {
        }
    }

    private fun synthWoodTap(freq: Double, decay: Double, durationMs: Int, noiseAmt: Double): ShortArray {
        val n = (sampleRate * durationMs) / 1000
        val out = ShortArray(n)
        val rng = Random(42)
        for (i in 0 until n) {
            val t = i.toDouble() / sampleRate
            val env = exp(-t * decay)
            val tone = sin(2.0 * PI * freq * t) * 0.7 + sin(2.0 * PI * (freq * 2.1) * t) * 0.3
            val noise = (rng.nextDouble() * 2.0 - 1.0) * exp(-t * 95.0)
            val s = (tone * (1.0 - noiseAmt) + noise * noiseAmt) * env * 0.85
            out[i] = (s.coerceIn(-1.0, 1.0) * 32767).toInt().toShort()
        }
        return out
    }

    private fun synthCapture(): ShortArray {
        val n = (sampleRate * 115) / 1000
        val out = ShortArray(n)
        val rng = Random(7)
        for (i in 0 until n) {
            val t = i.toDouble() / sampleRate
            val env1 = exp(-t * 36.0)
            val body = sin(2.0 * PI * 180.0 * t) * 0.65 + sin(2.0 * PI * 420.0 * t) * 0.28
            val snap = (rng.nextDouble() * 2.0 - 1.0) * exp(-t * 80.0) * 0.55
            val s = (body * env1 + snap) * 0.9
            out[i] = (s.coerceIn(-1.0, 1.0) * 32767).toInt().toShort()
        }
        return out
    }

    private fun synthCastle(): ShortArray {
        val first = synthWoodTap(230.0, 40.0, 68, 0.26)
        val second = synthWoodTap(280.0, 38.0, 72, 0.24)
        val gap = (sampleRate * 80) / 1000
        val out = ShortArray(first.size + gap + second.size)
        first.copyInto(out, 0)
        second.copyInto(out, first.size + gap)
        return out
    }

    private fun synthCheck(): ShortArray {
        val n = (sampleRate * 190) / 1000
        val out = ShortArray(n)
        for (i in 0 until n) {
            val t = i.toDouble() / sampleRate
            val env = exp(-t * 16.0)
            val tone = sin(2.0 * PI * 660.0 * t) * 0.55 + sin(2.0 * PI * 990.0 * t) * 0.35
            val click = if (i < 400) sin(2.0 * PI * 260.0 * t) * exp(-t * 60.0) * 0.4 else 0.0
            out[i] = ((tone * env * 0.72 + click).coerceIn(-1.0, 1.0) * 32767).toInt().toShort()
        }
        return out
    }

    private fun synthPromote(): ShortArray = concatNotes(listOf(523.25 to 90, 659.25 to 90, 783.99 to 150), 0.7)

    private fun synthPuzzleOk(): ShortArray = concatNotes(listOf(587.33 to 85, 880.0 to 165), 0.72)

    private fun synthPuzzleFail(): ShortArray = concatNotes(listOf(280.0 to 110, 200.0 to 180), 0.65)

    private fun synthBlunder(): ShortArray {
        val n = (sampleRate * 260) / 1000
        val out = ShortArray(n)
        for (i in 0 until n) {
            val t = i.toDouble() / sampleRate
            val env = exp(-t * 9.0)
            val f = if (t < 0.11) 210.0 else 155.0
            val s = (sin(2.0 * PI * f * t) * 0.65 + sin(2.0 * PI * (f * 1.498) * t) * 0.25) * env * 0.75
            out[i] = (s.coerceIn(-1.0, 1.0) * 32767).toInt().toShort()
        }
        return out
    }

    private fun synthGameStart(): ShortArray = concatNotes(listOf(392.0 to 80, 523.25 to 120), 0.6)

    private fun synthGameEnd(): ShortArray = concatNotes(listOf(523.25 to 110, 659.25 to 110, 523.25 to 110, 783.99 to 260), 0.65)

    private fun synthTick(): ShortArray = synthWoodTap(freq = 920.0, decay = 75.0, durationMs = 45, noiseAmt = 0.15)

    private fun concatNotes(notes: List<Pair<Double, Int>>, gain: Double): ShortArray {
        val parts = notes.map { (freq, ms) ->
            val n = (sampleRate * ms) / 1000
            ShortArray(n) { i ->
                val t = i.toDouble() / sampleRate
                val attack = (i / 110.0).coerceAtMost(1.0)
                val env = attack * exp(-t * 10.0)
                val s = (sin(2.0 * PI * freq * t) * 0.75 + sin(2.0 * PI * freq * 2.0 * t) * 0.18) * env * gain
                (s.coerceIn(-1.0, 1.0) * 32767).toInt().toShort()
            }
        }
        val total = parts.sumOf { it.size }
        val out = ShortArray(total)
        var offset = 0
        for (p in parts) {
            p.copyInto(out, offset)
            offset += p.size
        }
        return out
    }

    private fun writeWav(file: File, pcm: ShortArray) {
        val dataSize = pcm.size * 2
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray())
        header.putInt(36 + dataSize)
        header.put("WAVE".toByteArray())
        header.put("fmt ".toByteArray())
        header.putInt(16) // PCM chunk size
        header.putShort(1) // PCM format
        header.putShort(1) // Mono
        header.putInt(sampleRate)
        header.putInt(sampleRate * 2) // byte rate
        header.putShort(2) // block align
        header.putShort(16) // bits per sample
        header.put("data".toByteArray())
        header.putInt(dataSize)

        val pcmBuf = ByteBuffer.allocate(dataSize).order(ByteOrder.LITTLE_ENDIAN)
        for (sample in pcm) {
            pcmBuf.putShort(sample)
        }
        FileOutputStream(file).use { out ->
            out.write(header.array())
            out.write(pcmBuf.array())
        }
    }
}
