package com.voyagersquare.chess_m2

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.ArrayDeque

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.voyagersquare.chess_m2/native"
    private val eventChannelName = "com.voyagersquare.chess_m2/stockfish_stream"

    private var eventSink: EventChannel.EventSink? = null
    private val pendingEvents = ArrayDeque<Map<String, String>>()
    private var stockfish: StockfishProcess? = null
    private var soundManager: SoundManager? = null
    private var ttsManager: TtsManager? = null

    private fun emitEvent(event: Map<String, String>) {
        val sink = eventSink
        if (sink != null) {
            sink.success(event)
        } else {
            synchronized(pendingEvents) {
                if (pendingEvents.size >= 500) pendingEvents.removeFirst()
                pendingEvents.addLast(event)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        soundManager = SoundManager(this)
        ttsManager = TtsManager(this)
        stockfish = StockfishProcess(
            context = this,
            onLine = { line ->
                emitEvent(mapOf("type" to "line", "data" to line))
            },
            onStateChange = { state ->
                emitEvent(mapOf("type" to "state", "data" to state))
            }
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    if (events != null) {
                        val buffered = synchronized(pendingEvents) {
                            val list = pendingEvents.toList()
                            pendingEvents.clear()
                            list
                        }
                        for (ev in buffered) {
                            events.success(ev)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sfInfo" -> result.success(stockfish?.getInfo())
                    "sfStart" -> result.success(stockfish?.start() ?: false)
                    "sfStop" -> {
                        stockfish?.stop()
                        synchronized(pendingEvents) { pendingEvents.clear() }
                        result.success(true)
                    }
                    "sfSend" -> {
                        val cmd = call.argument<String>("command") ?: ""
                        result.success(if (cmd.isNotBlank()) stockfish?.send(cmd) ?: false else false)
                    }
                    "playSound" -> {
                        val name = call.argument<String>("name") ?: "move"
                        val volume = (call.argument<Double>("volume") ?: 0.85).toFloat()
                        soundManager?.play(name, volume)
                        result.success(true)
                    }
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val lang = call.argument<String>("lang") ?: "hr"
                        val flush = call.argument<Boolean>("flush") ?: true
                        ttsManager?.speak(text, lang, flush)
                        result.success(true)
                    }
                    "stopSpeak" -> {
                        ttsManager?.stop()
                        result.success(true)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            startActivity(intent)
                            result.success(true)
                        } catch (t: Throwable) {
                            result.error("URL_ERROR", t.message, null)
                        }
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val title = call.argument<String>("title") ?: "Chess trAIner PGN"
                        try {
                            val sendIntent = Intent().apply {
                                action = Intent.ACTION_SEND
                                putExtra(Intent.EXTRA_TEXT, text)
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                type = "text/plain"
                            }
                            startActivity(Intent.createChooser(sendIntent, title))
                            result.success(true)
                        } catch (t: Throwable) {
                            result.error("SHARE_ERROR", t.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        stockfish?.stop()
        soundManager?.release()
        ttsManager?.release()
        super.onDestroy()
    }
}
