package com.bilivideo.bili_audio

import android.content.Context
import android.view.Gravity
import android.view.TextureView
import android.widget.FrameLayout
import androidx.media3.common.*
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.MergingMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class VideoFactory(private val messenger: BinaryMessenger) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, id: Int, args: Any?) = VideoSurface(context, messenger, id)
}

class VideoSurface(context: Context, messenger: BinaryMessenger, id: Int) : PlatformView {
    private val root = FrameLayout(context)
    private val texture = TextureView(context)
    private val channel = MethodChannel(messenger, "bili/video/$id")
    private val warmup = VideoWarmup(context)
    private val player = ExoPlayer.Builder(context).build()
    private var ratio = 16f / 9
    private fun fit() {
        if (root.width == 0 || root.height == 0) return
        val w = minOf(root.width.toFloat(), root.height * ratio)
        texture.layoutParams = FrameLayout.LayoutParams(w.toInt(), (w / ratio).toInt(), Gravity.CENTER)
    }
    init {
        root.addView(texture)
        root.addOnLayoutChangeListener { _, l,t,r,b,ol,ot,or,ob ->
            if (r-l != or-ol || b-t != ob-ot) fit()
        }
        player.setVideoTextureView(texture)
        player.setAudioAttributes(AudioAttributes.DEFAULT, true)
        player.setHandleAudioBecomingNoisy(true)
        player.addListener(object: Player.Listener {
            override fun onVideoSizeChanged(size: VideoSize) {
                if (size.width > 0 && size.height > 0) {
                    ratio = size.width * size.pixelWidthHeightRatio / size.height
                    fit()
                }
            }
        })
        channel.setMethodCallHandler { call, result ->
            try {
                val wasPlaying = player.playWhenReady && player.playbackState != Player.STATE_ENDED
                when (call.method) {
                    "load" -> {
                        val factory = ProgressiveMediaSource.Factory(warmup.playback())
                        fun source(key: String) = factory.createMediaSource(MediaItem.fromUri(call.argument<String>(key)!!))
                        player.setPlaybackSpeed(1f)
                        player.setMediaSource(MergingMediaSource(source("video"), source("audio")),
                            call.argument<Number>("ms")!!.toLong())
                        player.prepare()
                        player.playWhenReady = call.argument<Boolean>("play") == true
                    }
                    "play" -> {
                        if (player.playbackState == Player.STATE_ENDED) player.seekTo(0)
                        player.play()
                    }
                    "pause", "transfer" -> player.pause()
                    "speed" -> player.setPlaybackSpeed(if (call.arguments == true) 2f else 1f)
                    "seek" -> player.seekTo((call.arguments as Number).toLong())
                    "warm" -> {
                        warmup.prepare(listOfNotNull(call.argument<String>("video"), call.argument<String>("audio")))
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    "snapshot" -> Unit
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(mapOf("ms" to player.currentPosition, "duration" to player.duration.coerceAtLeast(0),
                    "play" to if (call.method == "transfer") wasPlaying else (player.playWhenReady && player.playbackState != Player.STATE_ENDED),
                    "active" to player.isPlaying, "ended" to (player.playbackState == Player.STATE_ENDED),
                    "loading" to (player.playbackState == Player.STATE_BUFFERING),
                    "error" to player.playerError?.errorCodeName))
            } catch (e: Exception) {
                result.error("video", e.javaClass.simpleName, null)
            }
        }
    }
    override fun getView() = root
    override fun dispose() {
        channel.setMethodCallHandler(null)
        warmup.release()
        player.release()
    }
}
