package dev.tapnaut.samplecalls;

import android.app.Activity;
import android.app.NotificationManager;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.LinearLayout;

/** The full-screen incoming call, shown over the lock screen (a full-screen intent). */
public class CallActivity extends Activity {
    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 160, 48, 48);
        root.addView(Ui.text(this, "Incoming call from Alice", 26));
        root.addView(Ui.button(this, "Accept", new View.OnClickListener() {
            @Override public void onClick(View v) {
                getSystemService(NotificationManager.class).cancel(MainActivity.CALL);
                Log.i(MainActivity.TAG, "accepted on the call screen");
                startActivity(new android.content.Intent(CallActivity.this, MainActivity.class)
                        .putExtra("state", "In call with Alice")
                        .addFlags(android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP));
                finish();
            }
        }));
        setContentView(root);
        Log.i(MainActivity.TAG, "full-screen call shown");
    }
}
