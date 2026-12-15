package com.ryanheise.audioservice;

import android.content.res.Resources;
import android.graphics.*;

/** Compose only artwork. SystemUI owns the labels, transport buttons and seek bar. */
final class TwilightArtwork {
    private static final int W = 448, H = 252;

    static Bitmap render(Bitmap cover, Resources resources) {
        Bitmap result = Bitmap.createBitmap(W, H, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(result);
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        canvas.drawColor(0xff493965);
        if (cover != null) {
            float scale = Math.max((float) W / cover.getWidth(), (float) H / cover.getHeight());
            float x = (W - scale * cover.getWidth()) / 2f;
            float y = (H - scale * cover.getHeight()) / 2f;
            canvas.drawBitmap(cover, null, new RectF(x, y, W - x, H - y), paint);
        } else {
            paint.setShader(new LinearGradient(0, H, W, 0,
                    new int[]{0xff292347, 0xff715989, 0xffffb6a1}, null, Shader.TileMode.CLAMP));
            canvas.drawPaint(paint);
            paint.setShader(null);
            paint.setColor(0xffffdec4);
            for (int i = 1; i <= 32; i++)
                canvas.drawCircle(i * 71 % W, i * i * 13 % H, i % 4 == 0 ? 2f : 1f, paint);
            Bitmap mascot = BitmapFactory.decodeResource(resources, R.drawable.biliz_mascot);
            if (mascot != null) {
                RectF bounds = new RectF(230, 44, 394, 208);
                Path clip = new Path();
                clip.addRoundRect(bounds, 48, 48, Path.Direction.CW);
                canvas.save();
                canvas.clipPath(clip);
                canvas.drawBitmap(mascot, null, bounds, paint);
                canvas.restore();
            }
        }
        paint.setShader(new LinearGradient(0, 0, W, 0,
                new int[]{0xc31e1837, 0x56292144, 0x00ffbc93, 0x20ffbc93},
                new float[]{0, .43f, .74f, 1}, Shader.TileMode.CLAMP));
        canvas.drawPaint(paint);
        paint.setShader(new LinearGradient(0, H * .52f, 0, H,
                0x0018112c, 0xa018112c, Shader.TileMode.CLAMP));
        canvas.drawPaint(paint);
        return result;
    }
}
