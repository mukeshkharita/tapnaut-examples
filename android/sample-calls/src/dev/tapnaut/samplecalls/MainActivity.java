package dev.tapnaut.samplecalls;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.RemoteInput;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

/** One screen: a status line, buttons that post notifications a moment later, and a contact. */
public class MainActivity extends Activity {
    static final String TAG = "SampleCalls";
    static final int CALL = 1, MESSAGE = 2;

    private TextView status;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        channels(this);
        final LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 96, 48, 48);
        TextView title = new TextView(this);
        title.setText("Sample Calls");
        title.setTextSize(26);
        status = new TextView(this);
        status.setTextSize(18);
        status.setText("No calls");
        root.addView(title);
        root.addView(status);
        // No lambdas: built against android.jar alone, which has no LambdaMetafactory.
        final Context me = this;
        root.addView(button("Ring me", new android.view.View.OnClickListener() {
            @Override public void onClick(android.view.View v) {
                later(new Runnable() { @Override public void run() { ring(me); } });
            }
        }));
        root.addView(button("Message me", new android.view.View.OnClickListener() {
            @Override public void onClick(android.view.View v) {
                later(new Runnable() { @Override public void run() { message(me); } });
            }
        }));
        TextView family = new TextView(this);
        family.setText("Family");
        family.setTextSize(20);
        family.setPadding(0, 48, 0, 48);
        family.setOnLongClickListener(new android.view.View.OnLongClickListener() {
            @Override public boolean onLongClick(android.view.View v) {  // a long press opens Rename
                root.addView(button("Rename", new android.view.View.OnClickListener() {
                    @Override public void onClick(android.view.View w) { status.setText("Renaming Family"); }
                }));
                return true;
            }
        });
        root.addView(family);
        setContentView(root);
        show(getIntent());
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        show(intent);
    }

    private void show(Intent intent) {
        String state = intent == null ? null : intent.getStringExtra("state");
        if (state != null) {
            status.setText(state);
            Log.i(TAG, "state: " + state);
        }
    }

    private Button button(String text, android.view.View.OnClickListener click) {
        Button b = new Button(this);
        b.setText(text);
        b.setOnClickListener(click);
        return b;
    }

    private static void later(Runnable r) {
        new Handler(Looper.getMainLooper()).postDelayed(r, 2000);
    }

    static void channels(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        nm.createNotificationChannel(new NotificationChannel("calls", "Calls", NotificationManager.IMPORTANCE_HIGH));
        nm.createNotificationChannel(new NotificationChannel("messages", "Messages", NotificationManager.IMPORTANCE_HIGH));
    }

    static PendingIntent open(Context c, String state, int code) {
        Intent i = new Intent(c, MainActivity.class).putExtra("state", state)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        return PendingIntent.getActivity(c, code, i, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    static PendingIntent action(Context c, String what, int code, boolean mutable) {
        Intent i = new Intent(c, Actions.class).setAction(what);
        return PendingIntent.getBroadcast(c, code, i,
                (mutable ? PendingIntent.FLAG_MUTABLE : PendingIntent.FLAG_IMMUTABLE) | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    static void ring(Context c) {
        Notification n = new Notification.Builder(c, "calls")
                .setSmallIcon(android.R.drawable.sym_call_incoming)
                .setContentTitle("Alice is calling")
                .setContentText("Incoming video call")
                .setCategory(Notification.CATEGORY_CALL)
                .setOngoing(true)
                .setContentIntent(open(c, "Opened from the call notification", 10))
                .addAction(new Notification.Action.Builder(null, "Decline", action(c, "decline", 11, false)).build())
                // Answer opens the call screen directly (an activity, not a broadcast trampoline).
                .addAction(new Notification.Action.Builder(null, "Answer", open(c, "In call with Alice", 12)).build())
                .build();
        c.getSystemService(NotificationManager.class).notify(CALL, n);
        Log.i(TAG, "ringing");
    }

    static void message(Context c) {
        RemoteInput input = new RemoteInput.Builder("reply").setLabel("Reply").build();
        Notification n = new Notification.Builder(c, "messages")
                .setSmallIcon(android.R.drawable.sym_action_chat)
                .setContentTitle("Alice")
                .setContentText("Are you coming?")
                .setContentIntent(open(c, "Opened from the message", 20))
                .addAction(new Notification.Action.Builder(null, "Reply", action(c, "reply", 21, true))
                        .addRemoteInput(input).build())
                .build();
        c.getSystemService(NotificationManager.class).notify(MESSAGE, n);
        Log.i(TAG, "message posted");
    }
}
