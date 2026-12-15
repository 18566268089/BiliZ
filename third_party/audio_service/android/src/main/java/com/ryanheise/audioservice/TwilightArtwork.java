package com.ryanheise.audioservice;

import android.graphics.*;

/** Keep the cover and app identity separate. Only expanded notifications get a badge. */
final class TwilightArtwork {
    private static final int SIZE = 224;
    private TwilightArtwork() {}

    private static void crop(Canvas canvas, Bitmap source, RectF bounds, float radius) {
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        BitmapShader shader = new BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP);
        float scale = Math.max(bounds.width() / source.getWidth(), bounds.height() / source.getHeight());
        Matrix matrix = new Matrix();
        matrix.setScale(scale, scale);
        matrix.postTranslate(bounds.centerX() - source.getWidth() * scale / 2f,
                bounds.centerY() - source.getHeight() * scale / 2f);
        shader.setLocalMatrix(matrix);
        paint.setShader(shader);
        canvas.drawRoundRect(bounds, radius, radius, paint);
    }

    static Bitmap thumbnail(Bitmap source) {
        Bitmap out = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(out);
        RectF bounds = new RectF(0, 0, SIZE, SIZE);
        if (source != null) {
            crop(canvas, source, bounds, 38);
        } else {
            // No artwork yet: never substitute a launcher icon in the compact layout.
            Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            paint.setShader(new LinearGradient(0, 0, SIZE, SIZE,
                    0xffffc3d8, 0xff95639d, Shader.TileMode.CLAMP));
            canvas.drawRoundRect(bounds, 38, 38, paint);
            paint.setShader(null);
            paint.setColor(Color.WHITE);
            paint.setStrokeCap(Paint.Cap.ROUND);
            paint.setStrokeWidth(11);
            int[] heights = {18, 38, 58, 28, 46, 16};
            for (int i = 0; i < heights.length; i++) {
                int x = 52 + i * 24;
                canvas.drawLine(x, 112 - heights[i], x, 112 + heights[i], paint);
            }
        }
        return out;
    }

    static Bitmap expanded(Bitmap thumbnail, Bitmap mascot) {
        Bitmap out = Bitmap.createBitmap(240, 240, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(out);
        canvas.drawBitmap(thumbnail, null, new RectF(0, 0, SIZE, SIZE), null);
        Paint white = new Paint(Paint.ANTI_ALIAS_FLAG);
        white.setColor(Color.WHITE);
        canvas.drawRoundRect(new RectF(146, 146, 240, 240), 29, 29, white);
        crop(canvas, mascot, new RectF(152, 152, 234, 234), 23);
        return out;
    }
}
