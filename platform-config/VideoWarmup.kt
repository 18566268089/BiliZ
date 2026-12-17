package com.bilivideo.bili_audio

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import androidx.media3.database.StandaloneDatabaseProvider
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.cache.CacheDataSource
import androidx.media3.datasource.cache.CacheWriter
import androidx.media3.datasource.cache.LeastRecentlyUsedCacheEvictor
import androidx.media3.datasource.cache.SimpleCache
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.Future

// Only speculative prefixes are written. Playback never waits for a cache lock.
internal class VideoWarmup(context: Context) {
    private val app = context.applicationContext
    private val worker = Executors.newSingleThreadExecutor()
    private var pending: Future<*>? = null
    private val http = DefaultHttpDataSource.Factory().setUserAgent("Mozilla/5.0")
        .setDefaultRequestProperties(mapOf("Referer" to "https://www.bilibili.com/"))

    companion object {
        @Volatile private var cache: SimpleCache? = null
        @Synchronized private fun shared(app: Context): SimpleCache {
            return cache ?: SimpleCache(File(app.cacheDir, "portrait-prefix"),
                LeastRecentlyUsedCacheEvictor(8L * 1024 * 1024),
                StandaloneDatabaseProvider(app)).also { cache = it }
        }
    }

    fun playback(): DataSource.Factory {
        return try {
            CacheDataSource.Factory().setCache(shared(app)).setUpstreamDataSourceFactory(http)
                .setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR).setCacheWriteDataSinkFactory(null)
        } catch (_: Exception) {
            http
        }
    }

    fun prepare(urls: List<String>) {
        pending?.cancel(true)
        pending = worker.submit {
            try {
                val network = app.getSystemService(ConnectivityManager::class.java)
                for (url in urls) {
                    if (Thread.currentThread().isInterrupted || network.isActiveNetworkMetered ||
                        network.getNetworkCapabilities(network.activeNetwork)
                            ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) != true) break
                    val source = CacheDataSource.Factory().setCache(shared(app))
                        .setUpstreamDataSourceFactory(http).createDataSource()
                    val prefix = DataSpec.Builder().setUri(url).setLength(256L * 1024).build()
                    CacheWriter(source, prefix, null, null).cache()
                }
            } catch (_: Exception) {
                // Loading the original URL remains available after cache or network errors.
            }
        }
    }

    fun release() { worker.shutdownNow() }
}