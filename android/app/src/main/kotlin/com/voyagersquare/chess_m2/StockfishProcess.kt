package com.voyagersquare.chess_m2

import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.io.BufferedReader
import java.io.BufferedWriter
import java.io.File
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.util.ArrayDeque
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class StockfishProcess(
    private val context: Context,
    private val onLine: (String) -> Unit,
    private val onStateChange: (String) -> Unit
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val lock = Any()
    private val recentLog = ArrayDeque<String>()
    private var lastError: String? = null
    private var process: Process? = null
    private var writer: BufferedWriter? = null
    private var stdoutThread: Thread? = null
    private var stderrThread: Thread? = null
    private val running = AtomicBoolean(false)

    val executableFile: File
        get() = File(context.applicationInfo.nativeLibraryDir, "libstockfish.so")

    private fun logDiag(entry: String) {
        synchronized(recentLog) {
            if (recentLog.size >= 40) recentLog.removeFirst()
            recentLog.addLast(entry)
        }
    }

    fun isAvailable(): Boolean {
        val f = executableFile
        return f.exists() && f.length() > 100_000L
    }

    fun isRunning(): Boolean {
        val p = process ?: return false
        return running.get() && try {
            p.isAlive
        } catch (_: Throwable) {
            false
        }
    }

    fun getInfo(): Map<String, Any> {
        val f = executableFile
        val dirFiles = try {
            File(context.applicationInfo.nativeLibraryDir).list()?.toList() ?: emptyList()
        } catch (_: Throwable) {
            emptyList()
        }
        val logsCopy = synchronized(recentLog) { recentLog.toList() }
        return mapOf(
            "available" to isAvailable(),
            "running" to isRunning(),
            "path" to f.absolutePath,
            "nativeDirFiles" to dirFiles,
            "sizeBytes" to if (f.exists()) f.length() else 0L,
            "canExecute" to (f.exists() && f.canExecute()),
            "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
            "primaryAbi" to (Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"),
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}".trim(),
            "cpuCores" to Runtime.getRuntime().availableProcessors(),
            "lastError" to (lastError ?: ""),
            "recentLog" to logsCopy
        )
    }

    fun start(): Boolean {
        synchronized(lock) {
            if (isRunning()) return true
            stopInternal()
            lastError = null

            val bin = executableFile
            if (!bin.exists()) {
                val msg = "missing_binary:${bin.absolutePath}"
                lastError = msg
                logDiag("ERR: $msg")
                emitState("error:$msg")
                return false
            }
            if (!bin.canExecute()) {
                try {
                    bin.setExecutable(true, false)
                } catch (t: Throwable) {
                    logDiag("WARN: setExecutable failed: ${t.message}")
                }
            }

            return try {
                logDiag("START: ${bin.absolutePath} (size=${bin.length()}, canExec=${bin.canExecute()})")
                val pb = ProcessBuilder(bin.absolutePath)
                pb.directory(context.filesDir)
                pb.redirectErrorStream(false)
                val proc = pb.start()
                process = proc
                writer = BufferedWriter(OutputStreamWriter(proc.outputStream, Charsets.UTF_8))
                running.set(true)

                stdoutThread = Thread {
                    try {
                        BufferedReader(InputStreamReader(proc.inputStream, Charsets.UTF_8), 32768).use { reader ->
                            var line: String?
                            while (reader.readLine().also { line = it } != null) {
                                val text = line ?: continue
                                if (text.startsWith("Stockfish") ||
                                    text.startsWith("id name") ||
                                    text.startsWith("uciok") ||
                                    text.startsWith("readyok") ||
                                    text.startsWith("info string CRITICAL")
                                ) {
                                    logDiag("OUT: $text")
                                }
                                mainHandler.post { onLine(text) }
                                if (text.startsWith("info string CRITICAL ERROR")) {
                                    lastError = text
                                    mainHandler.post { onStateChange("critical_error:$text") }
                                }
                            }
                        }
                    } catch (t: Throwable) {
                        if (running.get()) {
                            val msg = "stdout_error:${t.javaClass.simpleName}:${t.message}"
                            lastError = msg
                            logDiag("ERR: $msg")
                            mainHandler.post { onStateChange(msg) }
                        }
                    } finally {
                        val exitCode = try {
                            proc.waitFor()
                        } catch (_: Throwable) {
                            -1
                        }
                        if (running.compareAndSet(true, false)) {
                            synchronized(lock) {
                                if (process === proc) {
                                    process = null
                                    writer = null
                                }
                            }
                            if (exitCode != 0) {
                                lastError = "exited:$exitCode"
                            }
                            logDiag("EXIT: code=$exitCode")
                            mainHandler.post { onStateChange("exited:$exitCode") }
                        }
                    }
                }.apply {
                    isDaemon = true
                    name = "sf19-stdout"
                    start()
                }

                stderrThread = Thread {
                    try {
                        BufferedReader(InputStreamReader(proc.errorStream, Charsets.UTF_8)).use { reader ->
                            var line: String?
                            while (reader.readLine().also { line = it } != null) {
                                val text = line ?: continue
                                if (text.isNotBlank()) {
                                    lastError = "stderr:$text"
                                    logDiag("STDERR: $text")
                                    mainHandler.post { onLine("info string STDERR $text") }
                                }
                            }
                        }
                    } catch (_: Throwable) {
                    }
                }.apply {
                    isDaemon = true
                    name = "sf19-stderr"
                    start()
                }

                emitState("started")
                true
            } catch (t: Throwable) {
                running.set(false)
                process = null
                writer = null
                val msg = "start_failed:${t.javaClass.simpleName}:${t.message}"
                lastError = msg
                logDiag("ERR: $msg")
                emitState("error:$msg")
                false
            }
        }
    }

    fun send(command: String): Boolean {
        synchronized(lock) {
            val w = writer ?: return false
            if (!isRunning()) {
                val msg = "write_failed:process_not_alive"
                lastError = msg
                logDiag("ERR: $msg cmd=$command")
                return false
            }
            return try {
                w.write(command)
                w.newLine()
                w.flush()
                true
            } catch (t: Throwable) {
                val msg = "write_failed:${t.message}"
                lastError = msg
                logDiag("ERR: $msg")
                emitState("error:$msg")
                false
            }
        }
    }

    fun stop() {
        synchronized(lock) {
            stopInternal()
        }
    }

    private fun stopInternal() {
        running.set(false)
        val w = writer
        val p = process
        writer = null
        process = null
        if (w != null) {
            try {
                w.write("quit")
                w.newLine()
                w.flush()
                w.close()
            } catch (_: Throwable) {
            }
        }
        if (p != null) {
            try {
                if (!p.waitFor(250, TimeUnit.MILLISECONDS)) {
                    p.destroyForcibly()
                }
            } catch (_: Throwable) {
                try {
                    p.destroy()
                } catch (_: Throwable) {
                }
            }
        }
    }

    private fun emitState(state: String) {
        mainHandler.post { onStateChange(state) }
    }
}
