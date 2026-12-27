package dev.tapnaut.samplecalls;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.view.View;

/** A stand-in for a call's remote video: a square moving across a coloured background. "Pause"
 *  freezes it (still, not blank); "Camera off" makes it black. */
public class VideoView extends View {
    boolean paused, off;
    private long frame;
    private final Paint paint = new Paint();

    public VideoView(Context c) {
        super(c);
        setContentDescription("Remote video");
    }

    @Override
    protected void onDraw(Canvas canvas) {
        int w = getWidth(), h = getHeight();
        if (off) {
            canvas.drawColor(Color.BLACK);
            return;
        }
        canvas.drawColor(Color.rgb(30, 90, 160));
        if (!paused) frame++;
        int size = h / 3;
        float x = (frame * 9) % Math.max(1, w - size);
        float y = (float) ((h - size) / 2 + Math.sin(frame / 8.0) * h / 4);
        paint.setColor(Color.rgb(250, 200, 40));
        canvas.drawRect(x, y, x + size, y + size, paint);
        paint.setColor(Color.WHITE);
        paint.setTextSize(36);
        canvas.drawText("frame " + frame, 20, 50, paint);
        if (!paused) postInvalidateOnAnimation();
    }
}
