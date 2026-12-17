package com.bilivideo.bili_audio

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.util.AtomicFile
import java.io.File
import android.app.Activity
import android.app.Notification
import android.app.NotificationManager
import android.media.session.MediaController
import android.media.session.MediaSession
import android.os.Build
import android.provider.Settings
import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioService
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.charset.Charset

class MainActivity : AudioServiceActivity() {
    private var request: MethodChannel.Result? = null
    private var coverFile: File? = null
    private var videoTextures: VideoTextureController? = null
    private val covers get() = File(filesDir, "folder-covers")

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        engine.platformViewsController.registry.registerViewFactory(
            "bili/video", VideoFactory(engine.dartExecutor.binaryMessenger))
        val textures = VideoTextureController(this, engine.renderer, engine.dartExecutor.binaryMessenger)
        videoTextures = textures
        MethodChannel(engine.dartExecutor.binaryMessenger, "bili/video_texture").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "create" -> result.success(textures.create())
                    "dispose" -> {
                        val id = (call.arguments as? Number)?.toInt()
                        if (id != null) textures.dispose(id)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("video_texture", e.javaClass.simpleName, null)
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"bili/covers").setMethodCallHandler { call, result ->
            val id = call.arguments as? String
            if (call.method == "list") {
                result.success(covers.listFiles()?.filter { it.extension == "jpg" }
                    ?.associate { it.nameWithoutExtension to it.absolutePath } ?: emptyMap<String,String>())
            } else if (id == null || !id.matches(Regex("[a-f0-9]{64}"))) {
                result.error("id","无效文件夹",null)
            } else {
                val file = File(covers, "$id.jpg")
                when (call.method) {
                    "remove" -> {
                        if (!file.exists() || file.delete()) result.success(null)
                        else result.error("remove","无法移除封面",null)
                    }
                    "pick" -> {
                        if (request != null) result.error("busy","正在选择文件",null)
                        else try {
                            request = result
                            coverFile = file
                            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "image/*"
                            }, 3825)
                        } catch (_: Exception) {
                            request = null
                            coverFile = null
                            result.error("open","无法打开图片选择器",null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"bili/media_status").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "read" -> result.success(mediaStatus())
                    "twilight" -> {
                        AudioService.setTwilight(this, call.arguments == true)
                        result.success(null)
                    }
                    "retry" -> result.success(AudioService.retryPlaybackNotification())
                    "permission" -> {
                        val prefs = getSharedPreferences("playback", MODE_PRIVATE)
                        if (Build.VERSION.SDK_INT >= 33 && hasWindowFocus() &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                              android.content.pm.PackageManager.PERMISSION_GRANTED && !prefs.getBoolean("asked",false)) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 4826)
                            prefs.edit().putBoolean("asked",true).apply()
                        }
                        result.success(null)
                    }
                    "settings" -> {
                        val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            android.net.Uri.parse("package:$packageName"))
                        val intent = if (Build.VERSION.SDK_INT >= 26)
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        else details
                        try { startActivity(intent) } catch (_: Exception) { startActivity(details) }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("media", e.javaClass.simpleName, null) }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"bili/downloads").setMethodCallHandler { call, result ->
            if (call.method == "dir") {
                val dir = File(filesDir, "downloads")
                dir.mkdirs()
                result.success(dir.absolutePath)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"bili/lyrics").setMethodCallHandler { call, result ->
            if (call.method != "open") result.notImplemented()
            else if (request != null) result.error("busy","正在选择文件",null)
            else {
                request = result
                try {
                    startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }, 3824)
                } catch (e: Exception) {
                    request = null
                    result.error("open","无法启动文件选择器",null)
                }
            }
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 4826 && results.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED)
            AudioService.retryPlaybackNotification()
    }

    @Suppress("DEPRECATION")
    private fun mediaStatus(): Map<String, Any?> {
        val manager = getSystemService(NotificationManager::class.java)
        val sdk = Build.VERSION.SDK_INT
        val id = "com.bilivideo.audio.playback"
        val cards = manager.activeNotifications.map { it.notification }.filter {
            if (sdk >= 26) it.channelId == id else it.extras.containsKey(Notification.EXTRA_MEDIA_SESSION)
        }
        val card = cards.firstOrNull { it.extras.containsKey(Notification.EXTRA_MEDIA_SESSION) }
            ?: cards.firstOrNull()
        val layout = card?.extras?.getString("biliz.layout")
        val token = card?.extras?.getParcelable<MediaSession.Token>(Notification.EXTRA_MEDIA_SESSION)
        val controller = if (token != null) MediaController(this, token)
            else mediaController?.takeIf { it.packageName == packageName }
        return AudioService.playbackDiagnostics() + mapOf(
            "twilight" to AudioService.twilightPreference(this),
            "singleCover" to (layout == "single-cover"),
            "hasCover" to (card?.getLargeIcon() != null),
            "customCard" to (layout == "sakura-media" || layout == "sakura-system-cover"),
            "systemCover" to (layout == "sakura-system-cover"),
            "template" to card?.extras?.getString(Notification.EXTRA_TEMPLATE)?.substringAfterLast('$'),
            "customCompact" to (card?.contentView != null),
            "customExpanded" to (card?.bigContentView != null),
            "permission" to (sdk < 33 || checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED),
            "device" to "${Build.MANUFACTURER} ${Build.MODEL} · Android ${Build.VERSION.RELEASE} (API $sdk)",
            "enabled" to manager.areNotificationsEnabled(),
            "channel" to if (sdk >= 26) manager.getNotificationChannel(id)?.importance else -1,
            "cards" to cards.size,
            "token" to (token != null),
            "foreground" to cards.any { (it.flags and Notification.FLAG_FOREGROUND_SERVICE) != 0 },
            "state" to controller?.playbackState?.state,
            "metadata" to (controller?.metadata != null)
        )
    }

    private fun saveCover(uri: android.net.Uri, file: File) {
        val bitmap = if (Build.VERSION.SDK_INT >= 28) {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                val size = info.size
                val ratio = maxOf(size.width, size.height) / 768.0
                if (ratio > 1) decoder.setTargetSize(
                    maxOf(1, (size.width / ratio).toInt()), maxOf(1, (size.height / ratio).toInt()))
            }
        } else {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, opts) }
            require(opts.outWidth > 0 && opts.outHeight > 0)
            opts.inJustDecodeBounds = false
            while (maxOf(opts.outWidth, opts.outHeight) / opts.inSampleSize > 768) opts.inSampleSize *= 2
            contentResolver.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, opts) }!!
        }
        try {
            covers.mkdirs()
            val target = AtomicFile(file)
            val stream = target.startWrite()
            try {
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, 90, stream))
                target.finishWrite(stream)
            } catch (e: Exception) {
                target.failWrite(stream)
                throw e
            }
        } finally { bitmap.recycle() }
    }

    override fun onActivityResult(code: Int, status: Int, data: Intent?) {
        super.onActivityResult(code,status,data)
        if (code != 3824 && code != 3825) return
        val result = request ?: return
        request = null
        val file = coverFile
        coverFile = null
        val uri = data?.data
        if (status != Activity.RESULT_OK || uri == null) { result.success(null); return }
        if (code == 3825) {
            Thread {
                try {
                    saveCover(uri, requireNotNull(file))
                    runOnUiThread { result.success(file.absolutePath) }
                } catch (_: Exception) {
                    runOnUiThread { result.error("image","无法保存封面，请换一张图片重试",null) }
                }
            }.start()
            return
        }
        Thread {
            try {
                val out = ByteArrayOutputStream()
                contentResolver.openInputStream(uri)!!.use { stream ->
                    val buffer = ByteArray(8192)
                    while (true) {
                        val n = stream.read(buffer)
                        if (n < 0) break
                        require(out.size()+n <= 2097152)
                        out.write(buffer,0,n)
                    }
                }
                val bytes = out.toByteArray()
                val text = if (bytes.size >= 2 && ((bytes[0].toInt()==-1 && bytes[1].toInt()==-2) || (bytes[0].toInt()==-2 && bytes[1].toInt()==-1))) String(bytes,Charsets.UTF_16)
                    else try { Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes)).toString() }
                    catch (e: java.nio.charset.CharacterCodingException) { Charset.forName("GB18030").newDecoder().decode(ByteBuffer.wrap(bytes)).toString() }
                runOnUiThread { result.success(text) }
            } catch (e: Exception) { runOnUiThread { result.error("read","请选择 2 MB 以内的文本字幕文件",null) } }
        }.start()
    }

    override fun onDestroy() {
        videoTextures?.disposeAll()
        videoTextures = null
        super.onDestroy()
    }
}
