package com.bilivideo.bili_audio

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.widget.FrameLayout
import androidx.media3.common.*
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.source.MergingMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.view.TextureRegistry
import java.util.concurrent.atomic.AtomicInteger

private fun buildHttpFactory(): DefaultHttpDataSource.Factory =
    DefaultHttpDataSource.Factory()
        .setUserAgent("Mozilla/5.0")
        .setDefaultRequestProperties(mapOf("Referer" to "https://www.bilibili.com/"))
        .setAllowCrossProtocolRedirects(true)
        .setConnectTimeoutMs(15_000)
        .setReadTimeoutMs(15_000)

private fun buildLowLatencyPlayer(context: Context): ExoPlayer {
    val loadControl = DefaultLoadControl.Builder()
        .setBufferDurationsMs(
            6_000,
            15_000,
            500,
            1_000
        )
        .build()
    return ExoPlayer.Builder(context)
        .setLoadControl(loadControl)
        .build()
}

class VideoTextureController(
    private val context: Context,
    private val registry: TextureRegistry,
    private val messenger: BinaryMessenger
) {
    private val nextId = AtomicInteger(1000)
    private val sessions = mutableMapOf<Int, VideoTextureSession>()

    fun create(): Map<String, Any> {
        val id = nextId.incrementAndGet()
        val session = VideoTextureSession(context, registry, messenger, id) {
            sessions.remove(id)
        }
        sessions[id] = session
        return mapOf(
            "id" to id,
            "textureId" to session.activeTextureId,
            "ratio" to session.currentRatio.toDouble()
        )
    }

    fun dispose(id: Int) {
        sessions.remove(id)?.dispose()
    }

    fun disposeAll() {
        val all = sessions.values.toList()
        sessions.clear()
        all.forEach { it.dispose() }
    }
}

private class VideoTextureSession(
    context: Context,
    registry: TextureRegistry,
    messenger: BinaryMessenger,
    id: Int,
    private val onDisposed: () -> Unit
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "bili/video/$id")
    private val remoteFactory = ProgressiveMediaSource.Factory(buildHttpFactory())
    private val localFactory = ProgressiveMediaSource.Factory(DefaultDataSource.Factory(context))

    private var activeEntry = registry.createSurfaceTexture()
    private var standbyEntry = registry.createSurfaceTexture()
    private var activeSurface = Surface(activeEntry.surfaceTexture())
    private var standbySurface = Surface(standbyEntry.surfaceTexture())
    private var activePlayer = buildLowLatencyPlayer(context)
    private var standbyPlayer = buildLowLatencyPlayer(context)

    private var standbyVideoUri: String? = null
    private var standbyAudioUri: String? = null
    private var standbyRatio: Float? = null
    private var pendingWarmVideo: String? = null
    private var pendingWarmAudio: String? = null
    private var cleanupGen = 0
    private var warmGen = 0
    private var disposed = false

    var currentRatio = 16f / 9f
        private set
    val activeTextureId: Long
        get() = activeEntry.id()

    private fun mediaSourceFor(uri: String): MediaSource {
        val f = if (uri.startsWith("file:")) localFactory else remoteFactory
        return f.createMediaSource(MediaItem.fromUri(uri))
    }

    private fun startStandbyWarm(videoUri: String, audioUri: String) {
        if (disposed) return
        if (videoUri == standbyVideoUri && audioUri == standbyAudioUri && standbyPlayer.playerError == null) {
            return
        }
        resetStandbyImmediate()
        standbyVideoUri = videoUri
        standbyAudioUri = audioUri
        standbyPlayer.setMediaSource(
            MergingMediaSource(mediaSourceFor(videoUri), mediaSourceFor(audioUri)),
            0L
        )
        standbyPlayer.prepare()
    }

    private fun flushPendingWarmIfReady() {
        if (disposed || activePlayer.playbackState != Player.STATE_READY) return
        val v = pendingWarmVideo
        val a = pendingWarmAudio
        if (!v.isNullOrEmpty() && !a.isNullOrEmpty()) {
            pendingWarmVideo = null
            pendingWarmAudio = null
            startStandbyWarm(v, a)
        }
    }

    private fun attachListener(target: ExoPlayer) {
        target.addListener(object : Player.Listener {
            override fun onVideoSizeChanged(size: VideoSize) {
                if (size.width > 0 && size.height > 0) {
                    val computed = size.width * size.pixelWidthHeightRatio / size.height
                    if (target === activePlayer) {
                        currentRatio = computed
                    } else if (target === standbyPlayer) {
                        standbyRatio = computed
                    }
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (target === activePlayer && playbackState == Player.STATE_READY) {
                    flushPendingWarmIfReady()
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                if (target === standbyPlayer) {
                    standbyVideoUri = null
                    standbyAudioUri = null
                    standbyRatio = null
                }
            }
        })
    }

    private fun resetStandbyImmediate() {
        cleanupGen++
        standbyVideoUri = null
        standbyAudioUri = null
        standbyRatio = null
        standbyPlayer.playWhenReady = false
        standbyPlayer.volume = 0f
        standbyPlayer.stop()
        standbyPlayer.clearMediaItems()
    }

    private fun stateMap(method: String, wasPlaying: Boolean): Map<String, Any?> = mapOf(
        "ms" to activePlayer.currentPosition,
        "duration" to activePlayer.duration.coerceAtLeast(0),
        "play" to if (method == "transfer") wasPlaying else (activePlayer.playWhenReady && activePlayer.playbackState != Player.STATE_ENDED),
        "active" to activePlayer.isPlaying,
        "ended" to (activePlayer.playbackState == Player.STATE_ENDED),
        "loading" to (activePlayer.playbackState == Player.STATE_BUFFERING),
        "error" to activePlayer.playerError?.errorCodeName,
        "textureId" to activeEntry.id(),
        "ratio" to currentRatio.toDouble()
    )

    init {
        activePlayer.setVideoSurface(activeSurface)
        activePlayer.setAudioAttributes(AudioAttributes.DEFAULT, true)
        activePlayer.setHandleAudioBecomingNoisy(true)
        activePlayer.setWakeMode(C.WAKE_MODE_NETWORK)

        standbyPlayer.setVideoSurface(standbySurface)
        standbyPlayer.setAudioAttributes(AudioAttributes.DEFAULT, false)
        standbyPlayer.setHandleAudioBecomingNoisy(false)
        standbyPlayer.setWakeMode(C.WAKE_MODE_NONE)
        standbyPlayer.volume = 0f

        attachListener(activePlayer)
        attachListener(standbyPlayer)

        channel.setMethodCallHandler { call, result ->
            if (disposed) {
                result.success(null)
                return@setMethodCallHandler
            }
            try {
                val wasPlaying = activePlayer.playWhenReady && activePlayer.playbackState != Player.STATE_ENDED
                when (call.method) {
                    "load" -> {
                        val videoUri = call.argument<String>("video")!!
                        val audioUri = call.argument<String>("audio")!!
                        val startMs = call.argument<Number>("ms")!!.toLong()
                        val shouldPlay = call.argument<Boolean>("play") == true
                        pendingWarmVideo = null
                        pendingWarmAudio = null
                        val canHotSwap = videoUri == standbyVideoUri &&
                            audioUri == standbyAudioUri &&
                            standbyPlayer.playerError == null &&
                            standbyPlayer.playbackState != Player.STATE_IDLE
                        if (canHotSwap) {
                            val previousPlayer = activePlayer
                            val previousEntry = activeEntry
                            val previousSurface = activeSurface

                            previousPlayer.playWhenReady = false
                            previousPlayer.pause()
                            previousPlayer.volume = 0f
                            previousPlayer.setAudioAttributes(AudioAttributes.DEFAULT, false)
                            previousPlayer.setHandleAudioBecomingNoisy(false)
                            previousPlayer.setWakeMode(C.WAKE_MODE_NONE)

                            activePlayer = standbyPlayer
                            activeEntry = standbyEntry
                            activeSurface = standbySurface

                            standbyPlayer = previousPlayer
                            standbyEntry = previousEntry
                            standbySurface = previousSurface

                            val nextRatio = standbyRatio
                            standbyVideoUri = null
                            standbyAudioUri = null
                            standbyRatio = null
                            if (nextRatio != null) {
                                currentRatio = nextRatio
                            }

                            activePlayer.setPlaybackSpeed(1f)
                            activePlayer.volume = 1f
                            activePlayer.setAudioAttributes(AudioAttributes.DEFAULT, true)
                            activePlayer.setHandleAudioBecomingNoisy(true)
                            activePlayer.setWakeMode(C.WAKE_MODE_NETWORK)
                            if (startMs > 0L) {
                                activePlayer.seekTo(startMs)
                            }
                            activePlayer.playWhenReady = shouldPlay

                            val gen = ++cleanupGen
                            mainHandler.post {
                                if (!disposed && gen == cleanupGen) {
                                    standbyPlayer.stop()
                                    standbyPlayer.clearMediaItems()
                                }
                            }
                        } else {
                            resetStandbyImmediate()
                            activePlayer.stop()
                            activePlayer.setPlaybackSpeed(1f)
                            activePlayer.volume = 1f
                            activePlayer.setMediaSource(
                                MergingMediaSource(mediaSourceFor(videoUri), mediaSourceFor(audioUri)),
                                startMs
                            )
                            activePlayer.prepare()
                            activePlayer.playWhenReady = shouldPlay
                        }
                    }
                    "play" -> {
                        if (activePlayer.playbackState == Player.STATE_ENDED) activePlayer.seekTo(0)
                        activePlayer.play()
                    }
                    "pause", "transfer" -> activePlayer.pause()
                    "speed" -> activePlayer.setPlaybackSpeed(if (call.arguments == true) 2f else 1f)
                    "seek" -> activePlayer.seekTo((call.arguments as Number).toLong())
                    "warm" -> {
                        val videoUri = call.argument<String>("video")
                        val audioUri = call.argument<String>("audio")
                        if (!videoUri.isNullOrEmpty() && !audioUri.isNullOrEmpty()) {
                            pendingWarmVideo = videoUri
                            pendingWarmAudio = audioUri
                            if (activePlayer.playbackState == Player.STATE_READY) {
                                val gen = ++warmGen
                                mainHandler.postDelayed({
                                    if (!disposed && gen == warmGen) {
                                        flushPendingWarmIfReady()
                                    }
                                }, 220L)
                            }
                        }
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    "dispose" -> {
                        dispose()
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    "snapshot" -> Unit
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(stateMap(call.method, wasPlaying))
            } catch (e: Exception) {
                result.error("video", e.javaClass.simpleName, null)
            }
        }
    }

    fun dispose() {
        if (disposed) return
        disposed = true
        cleanupGen++
        pendingWarmVideo = null
        pendingWarmAudio = null
        channel.setMethodCallHandler(null)
        activePlayer.release()
        standbyPlayer.release()
        activeSurface.release()
        standbySurface.release()
        activeEntry.release()
        standbyEntry.release()
        onDisposed()
    }
}

class VideoFactory(private val messenger: BinaryMessenger) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, id: Int, args: Any?) = VideoSurface(context, messenger, id)
}

class VideoSurface(context: Context, messenger: BinaryMessenger, id: Int) : PlatformView {
    private val root = FrameLayout(context)
    private val texture = TextureView(context)
    private val channel = MethodChannel(messenger, "bili/video/$id")
    private val remoteFactory = ProgressiveMediaSource.Factory(buildHttpFactory())
    private val localFactory = ProgressiveMediaSource.Factory(DefaultDataSource.Factory(context))
    private var activePlayer = buildLowLatencyPlayer(context)
    private var standbyPlayer = buildLowLatencyPlayer(context)
    private var standbyVideoUri: String? = null
    private var standbyAudioUri: String? = null
    private var standbyRatio: Float? = null
    private var pendingWarmVideo: String? = null
    private var pendingWarmAudio: String? = null
    private var cleanupGen = 0
    private var warmGen = 0
    private var disposed = false
    private var ratio = 16f / 9

    private fun fit() {
        if (root.width == 0 || root.height == 0) return
        val w = minOf(root.width.toFloat(), root.height * ratio)
        texture.layoutParams = FrameLayout.LayoutParams(w.toInt(), (w / ratio).toInt(), Gravity.CENTER)
    }

    private fun mediaSourceFor(uri: String): MediaSource {
        val f = if (uri.startsWith("file:")) localFactory else remoteFactory
        return f.createMediaSource(MediaItem.fromUri(uri))
    }

    private fun startStandbyWarm(videoUri: String, audioUri: String) {
        if (disposed) return
        if (videoUri == standbyVideoUri && audioUri == standbyAudioUri && standbyPlayer.playerError == null) {
            return
        }
        resetStandby()
        standbyVideoUri = videoUri
        standbyAudioUri = audioUri
        standbyPlayer.setMediaSource(
            MergingMediaSource(mediaSourceFor(videoUri), mediaSourceFor(audioUri)),
            0L
        )
        standbyPlayer.prepare()
    }

    private fun attachListener(target: ExoPlayer) {
        target.addListener(object : Player.Listener {
            override fun onVideoSizeChanged(size: VideoSize) {
                if (size.width > 0 && size.height > 0) {
                    val computed = size.width * size.pixelWidthHeightRatio / size.height
                    if (target === activePlayer) {
                        ratio = computed
                        fit()
                    } else if (target === standbyPlayer) {
                        standbyRatio = computed
                    }
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (target === activePlayer && playbackState == Player.STATE_READY) {
                    val v = pendingWarmVideo
                    val a = pendingWarmAudio
                    if (!v.isNullOrEmpty() && !a.isNullOrEmpty()) {
                        pendingWarmVideo = null
                        pendingWarmAudio = null
                        startStandbyWarm(v, a)
                    }
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                if (target === standbyPlayer) {
                    standbyVideoUri = null
                    standbyAudioUri = null
                    standbyRatio = null
                }
            }
        })
    }

    private fun resetStandby() {
        cleanupGen++
        standbyVideoUri = null
        standbyAudioUri = null
        standbyRatio = null
        standbyPlayer.playWhenReady = false
        standbyPlayer.volume = 0f
        standbyPlayer.stop()
        standbyPlayer.clearMediaItems()
    }

    init {
        root.addView(texture)
        root.addOnLayoutChangeListener { _, l, t, r, b, ol, ot, or, ob ->
            if (r - l != or - ol || b - t != ob - ot) fit()
        }
        activePlayer.setVideoTextureView(texture)
        activePlayer.setAudioAttributes(AudioAttributes.DEFAULT, true)
        activePlayer.setHandleAudioBecomingNoisy(true)
        activePlayer.setWakeMode(C.WAKE_MODE_NETWORK)
        standbyPlayer.setAudioAttributes(AudioAttributes.DEFAULT, false)
        standbyPlayer.setHandleAudioBecomingNoisy(false)
        standbyPlayer.setWakeMode(C.WAKE_MODE_NONE)
        standbyPlayer.volume = 0f
        attachListener(activePlayer)
        attachListener(standbyPlayer)

        channel.setMethodCallHandler { call, result ->
            try {
                val wasPlaying = activePlayer.playWhenReady && activePlayer.playbackState != Player.STATE_ENDED
                when (call.method) {
                    "load" -> {
                        val videoUri = call.argument<String>("video")!!
                        val audioUri = call.argument<String>("audio")!!
                        val startMs = call.argument<Number>("ms")!!.toLong()
                        val shouldPlay = call.argument<Boolean>("play") == true
                        pendingWarmVideo = null
                        pendingWarmAudio = null
                        val canHotSwap = videoUri == standbyVideoUri &&
                            audioUri == standbyAudioUri &&
                            standbyPlayer.playerError == null &&
                            standbyPlayer.playbackState != Player.STATE_IDLE
                        if (canHotSwap) {
                            val previous = activePlayer
                            previous.playWhenReady = false
                            previous.pause()
                            previous.setAudioAttributes(AudioAttributes.DEFAULT, false)
                            previous.setHandleAudioBecomingNoisy(false)
                            previous.setWakeMode(C.WAKE_MODE_NONE)
                            previous.clearVideoTextureView(texture)

                            activePlayer = standbyPlayer
                            standbyPlayer = previous

                            val nextRatio = standbyRatio
                            standbyVideoUri = null
                            standbyAudioUri = null
                            standbyRatio = null

                            activePlayer.setPlaybackSpeed(1f)
                            activePlayer.volume = 1f
                            activePlayer.setAudioAttributes(AudioAttributes.DEFAULT, true)
                            activePlayer.setHandleAudioBecomingNoisy(true)
                            activePlayer.setWakeMode(C.WAKE_MODE_NETWORK)
                            activePlayer.setVideoTextureView(texture)
                            if (nextRatio != null) {
                                ratio = nextRatio
                                fit()
                            }
                            if (startMs > 0L) {
                                activePlayer.seekTo(startMs)
                            }
                            activePlayer.playWhenReady = shouldPlay

                            standbyPlayer.volume = 0f
                            val gen = ++cleanupGen
                            root.post {
                                if (!disposed && gen == cleanupGen) {
                                    standbyPlayer.stop()
                                    standbyPlayer.clearMediaItems()
                                }
                            }
                        } else {
                            resetStandby()
                            activePlayer.stop()
                            activePlayer.setPlaybackSpeed(1f)
                            activePlayer.volume = 1f
                            activePlayer.setMediaSource(
                                MergingMediaSource(mediaSourceFor(videoUri), mediaSourceFor(audioUri)),
                                startMs
                            )
                            activePlayer.prepare()
                            activePlayer.playWhenReady = shouldPlay
                        }
                    }
                    "play" -> {
                        if (activePlayer.playbackState == Player.STATE_ENDED) activePlayer.seekTo(0)
                        activePlayer.play()
                    }
                    "pause", "transfer" -> activePlayer.pause()
                    "speed" -> activePlayer.setPlaybackSpeed(if (call.arguments == true) 2f else 1f)
                    "seek" -> activePlayer.seekTo((call.arguments as Number).toLong())
                    "warm" -> {
                        val videoUri = call.argument<String>("video")
                        val audioUri = call.argument<String>("audio")
                        if (!videoUri.isNullOrEmpty() && !audioUri.isNullOrEmpty()) {
                            pendingWarmVideo = videoUri
                            pendingWarmAudio = audioUri
                            if (activePlayer.playbackState == Player.STATE_READY) {
                                val gen = ++warmGen
                                root.postDelayed({
                                    if (!disposed && gen == warmGen && activePlayer.playbackState == Player.STATE_READY) {
                                        val v = pendingWarmVideo
                                        val a = pendingWarmAudio
                                        if (!v.isNullOrEmpty() && !a.isNullOrEmpty()) {
                                            pendingWarmVideo = null
                                            pendingWarmAudio = null
                                            startStandbyWarm(v, a)
                                        }
                                    }
                                }, 220L)
                            }
                        }
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    "snapshot" -> Unit
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(
                    mapOf(
                        "ms" to activePlayer.currentPosition,
                        "duration" to activePlayer.duration.coerceAtLeast(0),
                        "play" to if (call.method == "transfer") wasPlaying else (activePlayer.playWhenReady && activePlayer.playbackState != Player.STATE_ENDED),
                        "active" to activePlayer.isPlaying,
                        "ended" to (activePlayer.playbackState == Player.STATE_ENDED),
                        "loading" to (activePlayer.playbackState == Player.STATE_BUFFERING),
                        "error" to activePlayer.playerError?.errorCodeName
                    )
                )
            } catch (e: Exception) {
                result.error("video", e.javaClass.simpleName, null)
            }
        }
    }

    override fun getView() = root

    override fun dispose() {
        disposed = true
        cleanupGen++
        pendingWarmVideo = null
        pendingWarmAudio = null
        channel.setMethodCallHandler(null)
        activePlayer.release()
        standbyPlayer.release()
    }
}
