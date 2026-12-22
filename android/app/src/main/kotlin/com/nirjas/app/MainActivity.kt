package com.nirjas.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.speech.tts.TextToSpeech
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    private val channel = "com.nirjas.app/share"

    // --- Text-to-speech (Phase 3): the word speaker button. Android's
    // own TextToSpeech engine, no plugin, no download, no network.
    // The engine initialises asynchronously; the first speak waits
    // for it and answers its Result from the init callback.
    private val ttsChannel = "com.nirjas.app/tts"
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeak: Pair<String, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupShareChannel(flutterEngine)
        setupTtsChannel(flutterEngine)
        setupProfilesChannel(flutterEngine)
        setupMorningCheckChannel(flutterEngine)
    }

    // --- Stage 2 morning check (2026-12-21): arm/cancel the native
    // JobScheduler job. No new dependency, no new user permission.
    private val morningCheckChannel = "com.nirjas.app/morning_check"

    private fun setupMorningCheckChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, morningCheckChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "armMorningCheck" -> {
                        MorningCheckScheduler.arm(
                            this,
                            call.argument<String>("indexUrl"),
                            call.argument<String>("newestHeldDate"),
                            call.argument<Boolean>("lowData") ?: false,
                            call.argument<String>("title"),
                            call.argument<String>("body"),
                            call.argument<String>("channelId"),
                            call.argument<String>("channelName"),
                        )
                        result.success(null)
                    }
                    "cancelMorningCheck" -> {
                        MorningCheckScheduler.cancel(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // --- Design profiles (M3): file picker / share / save-as.
    // No new dependency, no manifest change, no permission:
    // ACTION_OPEN_DOCUMENT and ACTION_CREATE_DOCUMENT are
    // user-mediated; sharing reuses the existing FileProvider
    // (cache-path) exactly like the share image.
    private val profilesChannel = "com.nirjas.app/profiles"
    private var pendingPick: MethodChannel.Result? = null
    private var pendingSave: Pair<String, MethodChannel.Result>? = null

    private fun setupProfilesChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, profilesChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickProfileFile" -> {
                        if (pendingPick != null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        pendingPick = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            // Profiles are JSON; some file managers
                            // label .json as octet-stream, so accept
                            // broadly and let Dart validation decide.
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/plain", "*/*"),
                            )
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, 4101)
                        } catch (e: Exception) {
                            pendingPick = null
                            result.success(null)
                        }
                    }

                    "shareProfileFile" -> {
                        val name = call.argument<String>("name")
                            ?: "nirjas-design.nirjas-profile.json"
                        val content = call.argument<String>("content") ?: ""
                        try {
                            val dir = java.io.File(cacheDir, "profiles")
                            dir.mkdirs()
                            // Filename is app-generated; strip any
                            // path separators defensively.
                            val safeName = name.replace("/", "_")
                                .replace("\\", "_")
                            val file = java.io.File(dir, safeName)
                            file.writeText(content)
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file,
                            )
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "application/json"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, safeName)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(intent, null))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    "saveProfileFile" -> {
                        if (pendingSave != null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val name = call.argument<String>("name")
                            ?: "nirjas-design.nirjas-profile.json"
                        val content = call.argument<String>("content") ?: ""
                        pendingSave = content to result
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, name)
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, 4102)
                        } catch (e: Exception) {
                            pendingSave = null
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            4101 -> {
                val result = pendingPick
                pendingPick = null
                val uri: Uri? = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result?.success(null)
                    return
                }
                // Read with a hard cap (512 KB); Dart validation
                // enforces the tighter 256 KB profile limit.
                Thread {
                    var text: String? = null
                    try {
                        contentResolver.openInputStream(uri)?.use { stream ->
                            val buffer = ByteArray(512 * 1024 + 1)
                            var total = 0
                            while (total < buffer.size) {
                                val read = stream.read(buffer, total, buffer.size - total)
                                if (read < 0) break
                                total += read
                            }
                            if (total <= 512 * 1024) {
                                text = String(buffer, 0, total, Charsets.UTF_8)
                            }
                        }
                    } catch (e: Exception) {
                        text = null
                    }
                    runOnUiThread { result?.success(text) }
                }.start()
            }

            4102 -> {
                val pending = pendingSave
                pendingSave = null
                val uri: Uri? = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null || pending == null) {
                    pending?.second?.success(false)
                    return
                }
                Thread {
                    var ok = false
                    try {
                        contentResolver.openOutputStream(uri, "wt")?.use { stream ->
                            stream.write(pending.first.toByteArray(Charsets.UTF_8))
                            ok = true
                        }
                    } catch (e: Exception) {
                        ok = false
                    }
                    runOnUiThread { pending.second.success(ok) }
                }.start()
            }
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }

    private fun speakNow(text: String): Boolean {
        return try {
            val engine = tts ?: return false
            engine.speak(
                text,
                TextToSpeech.QUEUE_FLUSH,
                null,
                "word-${System.currentTimeMillis()}",
            ) == TextToSpeech.SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    private fun setupTtsChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ttsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        if (text.isBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        if (ttsReady) {
                            result.success(speakNow(text))
                        } else if (tts == null) {
                            pendingSpeak = text to result
                            tts = TextToSpeech(applicationContext) { status ->
                                if (status == TextToSpeech.SUCCESS) {
                                    val lang = tts?.setLanguage(Locale.US)
                                    if (lang == TextToSpeech.LANG_MISSING_DATA ||
                                        lang == TextToSpeech.LANG_NOT_SUPPORTED
                                    ) {
                                        ttsReady = false
                                        pendingSpeak?.second?.success(false)
                                        pendingSpeak = null
                                    } else {
                                        // Slightly slower than 1.0: the
                                        // listener is a learner, not a race.
                                        tts?.setSpeechRate(0.9f)
                                        tts?.setPitch(1.0f)
                                        ttsReady = true
                                        val pending = pendingSpeak
                                        pendingSpeak = null
                                        pending?.second?.success(
                                            speakNow(pending.first),
                                        )
                                    }
                                } else {
                                    pendingSpeak?.second?.success(false)
                                    pendingSpeak = null
                                }
                            }
                        } else {
                            // Init still in progress: drop the older
                            // request and keep the newest one.
                            pendingSpeak?.second?.success(false)
                            pendingSpeak = text to result
                        }
                    }

                    "stop" -> {
                        tts?.stop()
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun setupShareChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // App-private cache dir, for the rendered share image.
                    "getCacheDir" -> result.success(cacheDir.absolutePath)

                    "shareImage" -> {
                        val path = call.argument<String>("path")
                        val text = call.argument<String>("text") ?: ""
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                File(path),
                            )
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_TEXT, text)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(
                                Intent.createChooser(intent, null),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        try {
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(
                                Intent.createChooser(intent, null),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
