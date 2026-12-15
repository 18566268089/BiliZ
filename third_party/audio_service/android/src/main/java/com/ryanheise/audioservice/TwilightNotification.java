package com.ryanheise.audioservice;

import android.app.Notification;
import android.app.PendingIntent;
import android.graphics.Bitmap;
import android.os.Bundle;
import android.os.SystemClock;
import android.support.v4.media.MediaDescriptionCompat;
import android.support.v4.media.MediaMetadataCompat;
import android.support.v4.media.session.MediaSessionCompat;
import android.support.v4.media.session.PlaybackStateCompat;
import android.text.format.DateUtils;
import android.widget.RemoteViews;
import androidx.core.app.NotificationCompat;

final class TwilightNotification {
    private TwilightNotification() {}

    static Notification build(AudioService service, NotificationCompat.Builder builder,
            MediaSessionCompat session, MediaMetadataCompat metadata, Bitmap art, boolean playing) {
        // Keep the session attached without asking the OEM MediaStyle template to draw buttons.
        Bundle extras = new Bundle();
        extras.putParcelable(Notification.EXTRA_MEDIA_SESSION,
                (android.media.session.MediaSession.Token) session.getSessionToken().getToken());
        extras.putString("biliz.layout", "twilight");
        builder.addExtras(extras);
        MediaDescriptionCompat description = metadata == null ? null : metadata.getDescription();
        CharSequence title = description == null ? "BiliZ" : description.getTitle();
        CharSequence artist = description == null ? "正在加载" : description.getSubtitle();
        builder.setContentTitle(title).setContentText(artist);
        PendingIntent open = session.getController().getSessionActivity();
        RemoteViews compact = layout(service, R.layout.bz_compact, title, artist, art, playing, open);
        RemoteViews expanded = layout(service, R.layout.bz_expanded, title, artist, art, playing, open);
        PlaybackStateCompat state = session.getController().getPlaybackState();
        long now = SystemClock.elapsedRealtime();
        long position = state == null ? 0 : Math.max(0, state.getPosition());
        boolean ticking = playing && state != null && state.getState() == PlaybackStateCompat.STATE_PLAYING;
        if (ticking && state.getLastPositionUpdateTime() > 0) {
            position += Math.max(0, now - state.getLastPositionUpdateTime()) * state.getPlaybackSpeed();
        }
        long duration = metadata == null ? 0 : metadata.getLong(MediaMetadataCompat.METADATA_KEY_DURATION);
        if (duration > 0) position = Math.min(duration, position);
        expanded.setChronometer(R.id.bz_clock, now - position, null, ticking);
        expanded.setTextViewText(R.id.bz_duration, duration > 0 ? "  /  " + DateUtils.formatElapsedTime(duration / 1000) : "");
        return builder.setStyle(new NotificationCompat.DecoratedCustomViewStyle())
                .setCustomContentView(compact).setCustomBigContentView(expanded).build();
    }

    private static RemoteViews layout(AudioService service, int resource, CharSequence title,
            CharSequence artist, Bitmap art, boolean playing, PendingIntent open) {
        RemoteViews view = new RemoteViews(service.getPackageName(), resource);
        if (art != null) view.setImageViewBitmap(R.id.bz_art, art);
        view.setTextViewText(R.id.bz_title, title);
        view.setTextViewText(R.id.bz_artist, artist);
        if (open != null) {
            view.setOnClickPendingIntent(R.id.bz_title, open);
            view.setOnClickPendingIntent(R.id.bz_artist, open);
        }
        view.setImageViewResource(R.id.bz_play, playing ? R.drawable.bz_pause : R.drawable.bz_play);
        view.setContentDescription(R.id.bz_play, playing ? "暂停" : "播放");
        view.setOnClickPendingIntent(R.id.bz_prev,
                service.buildMediaButtonPendingIntent(PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS));
        view.setOnClickPendingIntent(R.id.bz_play, service.buildMediaButtonPendingIntent(
                playing ? PlaybackStateCompat.ACTION_PAUSE : PlaybackStateCompat.ACTION_PLAY));
        view.setOnClickPendingIntent(R.id.bz_next,
                service.buildMediaButtonPendingIntent(PlaybackStateCompat.ACTION_SKIP_TO_NEXT));
        return view;
    }
}
