package com.toanbb.vie_lich

import android.app.WallpaperManager
import android.content.ComponentName
import android.content.Intent
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.toanbb.vie_lich/media_store"
    private val WALLPAPER_CHANNEL = "com.toanbb.vie_lich/wallpaper"
    private var previewRingtone: Ringtone? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Bật tràn viền qua WindowCompat thay vì enableEdgeToEdge() để tránh
        // kéo theo các lớp EdgeToEdgeApi23..29 gọi setStatusBarColor/setNavigationBarColor
        // bị Google Play cảnh báo lỗi thời trên Android 15+.
        WindowCompat.setDecorFitsSystemWindows(window, false)
    }

    override fun onDestroy() {
        previewRingtone?.stop()
        previewRingtone = null
        super.onDestroy()
    }

    override fun onDestroy() {
        previewRingtone?.stop()
        previewRingtone = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveSound" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    if (sourcePath == null) {
                        result.error("INVALID_ARGS", "sourcePath is null", null)
                        return@setMethodCallHandler
                    }
                    val uri = MediaStoreHelper.saveToMediaStore(this, sourcePath)
                    if (uri != null) {
                        result.success(uri)
                    } else {
                        result.error("SAVE_FAILED", "Không lưu được file", null)
                    }
                }
                "deleteSound" -> {
                    val deleted = MediaStoreHelper.deleteFromMediaStore(this)
                    result.success(deleted)
                }
                "existsSound" -> {
                    val exists = MediaStoreHelper.existsInMediaStore(this)
                    result.success(exists)
                }
                "playSystemNotificationSound" -> {
                    try {
                        previewRingtone?.stop()
                        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        previewRingtone = RingtoneManager.getRingtone(applicationContext, uri)
                        previewRingtone?.play()
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "copyContentUri" -> {
                    val uriStr = call.argument<String>("uri")
                    if (uriStr.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "uri is null", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val parsed = Uri.parse(uriStr)
                        if (parsed.scheme != "content") {
                            result.error("INVALID_SCHEME", "Only content:// URI is supported", null)
                            return@setMethodCallHandler
                        }
                        val outFile = File(cacheDir, "import_${System.currentTimeMillis()}.vielich")
                        val maxBytes = 200L * 1024L * 1024L
                        var total = 0L
                        contentResolver.openInputStream(parsed)?.use { input ->
                            outFile.outputStream().use { output ->
                                val buf = ByteArray(64 * 1024)
                                while (true) {
                                    val n = input.read(buf)
                                    if (n <= 0) break
                                    total += n
                                    if (total > maxBytes) {
                                        outFile.delete()
                                        result.error("FILE_TOO_LARGE", "File exceeds 200 MB", null)
                                        return@setMethodCallHandler
                                    }
                                    output.write(buf, 0, n)
                                }
                            }
                        } ?: run {
                            result.error("READ_FAILED", "Cannot open content URI", null)
                            return@setMethodCallHandler
                        }
                        result.success(outFile.absolutePath)
                    } catch (e: Exception) {
                        result.error("COPY_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WALLPAPER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openLiveWallpaperPicker" -> {
                    try {
                        val intent = Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER).apply {
                            putExtra(
                                WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT,
                                ComponentName(this@MainActivity, CalendarWallpaperService::class.java)
                            )
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            startActivity(Intent(WallpaperManager.ACTION_LIVE_WALLPAPER_CHOOSER))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "notifyConfigChanged" -> {
                    val intent = Intent(CalendarWallpaperService.ACTION_CONFIG_CHANGED).apply {
                        setPackage(packageName)
                    }
                    sendBroadcast(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}