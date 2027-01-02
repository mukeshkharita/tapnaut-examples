package dev.tapnaut.samplecalls;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.os.Bundle;
import android.view.MotionEvent;
import android.view.ScaleGestureDetector;
import android.view.View;

/** A game-like screen where everything is drawn, so no element carries its text: Tapnaut finds PLAY
 *  only with ocr: true. A tap on PLAY starts level 1, and a pinch (fingers apart) zooms in. */
public class GameActivity extends Activity {
    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        setContentView(new Board(this));
    }

    static class Board extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final RectF play = new RectF();
        private final ScaleGestureDetector pinch;
        private String title = "READY";
        private float scale = 1;

        Board(Context c) {
            super(c);
            pinch = new ScaleGestureDetector(c, new ScaleGestureDetector.SimpleOnScaleGestureListener() {
                @Override public boolean onScale(ScaleGestureDetector d) {
                    scale *= d.getScaleFactor();
                    if (scale > 1.2f) title = "ZOOMED";
                    invalidate();
                    return true;
                }
            });
        }

        @Override
        protected void onDraw(Canvas canvas) {
            float w = getWidth(), h = getHeight();
            canvas.drawColor(Color.rgb(20, 30, 60));
            paint.setTextAlign(Paint.Align.CENTER);
            paint.setTextSize(w / 9);
            paint.setColor(Color.WHITE);
            canvas.drawText(title, w / 2, h * 0.3f, paint);
            play.set(w * 0.25f, h * 0.65f, w * 0.75f, h * 0.77f);
            paint.setColor(Color.rgb(91, 76, 255));
            canvas.drawRect(play, paint);
            paint.setColor(Color.WHITE);
            canvas.drawText("PLAY", w / 2, play.centerY() + w / 27, paint);
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            pinch.onTouchEvent(e);
            if (e.getActionMasked() == MotionEvent.ACTION_UP && play.contains(e.getX(), e.getY())) {
                title = "LEVEL 1";
                invalidate();
            }
            return true;
        }
    }
}
