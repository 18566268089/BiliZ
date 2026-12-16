package com.ryanheise.audioservice;

import android.app.Notification;
import android.app.PendingIntent;
import android.graphics.Bitmap;
import android.os.Bundle;
import android.support.v4.media.MediaDescriptionCompat;
import android.support.v4.media.MediaMetadataCompat;
import android.support.v4.media.session.MediaSessionCompat;
import android.support.v4.media.session.PlaybackStateCompat;
import android.view.View;
import android.widget.RemoteViews;
import androidx.core.app.NotificationCompat;
import androidx.media.app.NotificationCompat.DecoratedMediaCustomViewStyle;
import androidx.media.app.NotificationCompat.MediaStyle;

final class TwilightNotification {
    private TwilightNotification() {}

    static Notification build(AudioService service, NotificationCompat.Builder builder,
            MediaSessionCompat session, MediaMetadataCompat metadata, Bitmap art,
            boolean playing, boolean systemCover) {
        // OriginOS owns the outer artwork slot, including its app badge.
        // The two RemoteViews must never reserve a second artwork column there.
        MediaStyle style = systemCover ? new MediaStyle() : new DecoratedMediaCustomViewStyle();
        if (systemCover) builder.setLargeIcon(art);
        style.setMediaSession(session.getSessionToken());
        if (systemCover) {
            service.addMediaActions(builder, style);
        } else {
            style.setShowActionsInCompactView();
        }
        Bundle extras = new Bundle();
        extras.putString("biliz.layout", systemCover ? "sakura-system-cover" : "sakura-media");
        builder.addExtras(extras);
        MediaDescriptionCompat description = metadata == null ? null : metadata.getDescription();
        CharSequence title = description == null ? "BiliZ" : description.getTitle();
        CharSequence artist = description == null ? "正在加载" : description.getSubtitle();
        builder.setContentTitle(title).setContentText(artist);
        PendingIntent open = session.getController().getSessionActivity();
        RemoteViews compact = layout(service, R.layout.bz_compact, title, artist, systemCover ? null : art, playing, open);
        // Android can automatically open the first row in the shade. Supply a compact
        // body for both slots so the mini player stays collapsed by default without a
        // duplicate custom expand arrow.
        RemoteViews big = layout(service, R.layout.bz_compact, title, artist, systemCover ? null : art, playing, open);
        return builder.setStyle(style).setColorized(false)
                .setCustomContentView(compact)
                .setCustomBigContentView(big)
                .build();
    }

    private static RemoteViews layout(AudioService service, int resource, CharSequence title,
            CharSequence artist, Bitmap art, boolean playing, PendingIntent open) {
        RemoteViews view = new RemoteViews(service.getPackageName(), resource);
        if (art == null) {
            view.setViewVisibility(R.id.bz_art, View.GONE);
        } else {
            view.setViewVisibility(R.id.bz_art, View.VISIBLE);
            view.setImageViewBitmap(R.id.bz_art, art);
        }
        view.setTextViewText(R.id.bz_title, title);
        view.setTextViewText(R.id.bz_artist, artist);
        if (open != null) {
            view.setOnClickPendingIntent(R.id.bz_art, open);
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
