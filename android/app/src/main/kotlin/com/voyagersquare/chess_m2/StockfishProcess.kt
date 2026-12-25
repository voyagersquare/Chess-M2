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
import java.util.concurrent.atomic.AtomicBoolean

class StockfishProcess(
    private val context: Context,
    private val onLine: (String) -> Unit,
    private val onStateChange: (String) -> Unit
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val lock = Any()
    private var process: Process? = null
    private var writer: BufferedWriter? = null
    private var stdoutThread: Thread? = null
    private var stderrThread: Thread? = null
    private val running = AtomicBoolean(false)

    val executableFile: File
        get() = File(context.applicationInfo.nativeLibraryDir, "libstockfish.so")

    fun isAvailable(): Boolean {
        val f = executableFile
        return f.exists() && f.length() > 100_000L
    }

    fun isRunning(): Boolean = running.get() && process != null

    fun getInfo(): Map<String, Any> {
        val f = executableFile
        return mapOf(
            "available" to isAvailable(),
            "running" to isRunning(),
            "path" to f.absolutePath,
            "sizeBytes" to if (f.exists()) f.length() else 0L,
            "canExecute" to (f.exists() && f.canExecute()),
            "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
            "primaryAbi" to (Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"),
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}".trim(),
            "cpuCores" to Runtime.getRuntime().availableProcessors()
        )
    }

    fun start(): Boolean {
        synchronized(lock) {
            if (isRunning()) return true
            stopInternal()

            val bin = executableFile
            if (!bin.exists()) {
                emitState("error:missing_binary:${bin.absolutePath}")
                return false
            }
            if (!bin.canExecute()) {
                try {
                    bin.setExecutable(true, false)
                } catch (_: Throwable) {
                }
            }

            return try {
                val pb = ProcessBuilder(bin.absolutePath)
                pb.directory(context.filesDir)
                pb.redirectErrorStream(false)
                val proc = pb.start()
                process = proc
                writer = BufferedWriter(OutputStreamWriter(proc.outputStream, Charsets.UTF_8))
                running.set(true)

                stdoutThread = Thread {
                    try {
                        BufferedReader(InputStreamReader(proc.inputStream, Charsets.UTF_8), 16384).use { reader ->
                            var line: String?
                            while (reader.readLine().also { line = it } != null) {
                                val text = line ?: continue
                                mainHandler.post { onLine(text) }
                                if (text.startsWith("info string CRITICAL ERROR")) {
                                    mainHandler.post { onStateChange("critical_error:$text") }
                                }
                            }
                        }
                    } catch (t: Throwable) {
                        if (running.get()) {
                            mainHandler.post { onStateChange("stdout_error:${t.message}") }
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
                emitState("error:start_failed:${t.javaClass.simpleName}:${t.message}")
                false
            }
        }
    }

    fun send(command: String): Boolean {
        synchronized(lock) {
            val w = writer ?: return false
            if (!running.get()) return false
            return try {
                w.write(command)
                w.newLine()
                w.flush()
                true
            } catch (t: Throwable) {
                emitState("error:write_failed:${t.message}")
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
                p.destroy()
            } catch (_: Throwable) {
            }
        }
    }

    private fun emitState(state: String) {
        mainHandler.post { onStateChange(state) }
    }
}
