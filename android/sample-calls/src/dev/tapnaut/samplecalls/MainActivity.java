package dev.tapnaut.samplecalls;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.RemoteInput;
import android.content.Context;
import android.content.Intent;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.os.SystemClock;
import android.text.Editable;
import android.text.TextWatcher;
import android.util.Log;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;

/**
 * Sample Calls' one long screen, top to bottom: status, notifications, network, video, backend,
 * search and a long contact list (a long press on Family renames it; Zoe is at the very bottom).
 * No lambdas: it's built against android.jar alone, which has no LambdaMetafactory.
 */
public class MainActivity extends Activity {
    static final String TAG = "SampleCalls";
    static final int CALL = 1, MESSAGE = 2;
    static final String[] CONTACTS = {"Alice", "Bob", "Carol", "Dave", "Erin", "Frank", "Grace", "Heidi",
            "Ivan", "Judy", "Mallory", "Niaj", "Olivia", "Peggy", "Rupert", "Sybil", "Trent", "Victor",
            "Walter", "Zoe"};

    private TextView status, network, sync;
    private LinearLayout contacts;
    private VideoView video;
    private final Handler main = new Handler(Looper.getMainLooper());

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        channels(this);
        final Context me = this;
        final LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 96, 48, 96);

        root.addView(Ui.text(this, "Sample Calls", 26));
        status = Ui.text(this, "No calls", 18);
        root.addView(status);

        // Notifications
        root.addView(Ui.button(this, "Ring me", new View.OnClickListener() {
            @Override public void onClick(View v) { later(new Runnable() { @Override public void run() { ring(me, false); } }); }
        }));
        root.addView(Ui.button(this, "Ring me full screen", new View.OnClickListener() {
            // The test locks the phone after this tap. A call that rings while the screen is still on shows
            // as a banner, not full screen (#78), so wait for the screen to go off, not a fixed time.
            @Override public void onClick(View v) { ringOnceScreenIsOff(SystemClock.elapsedRealtime() + 30000); }
        }));
        root.addView(Ui.button(this, "Message me", new View.OnClickListener() {
            @Override public void onClick(View v) { later(new Runnable() { @Override public void run() { message(me); } }); }
        }));

        // Network
        network = Ui.text(this, "Checking the network", 18);
        root.addView(network);

        // Video
        video = new VideoView(this);
        root.addView(video, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 420));
        root.addView(Ui.button(this, "Pause video", new View.OnClickListener() {
            @Override public void onClick(View v) { video.paused = !video.paused; video.invalidate(); }
        }));
        root.addView(Ui.button(this, "Camera off", new View.OnClickListener() {
            @Override public void onClick(View v) { video.off = !video.off; video.invalidate(); }
        }));

        // Backend
        server = new EditText(this);
        server.setHint("Server");
        server.setText("http://10.0.2.2:18765");
        root.addView(server);
        sync = Ui.text(this, "Not synced", 18);
        root.addView(Ui.button(this, "Sync", new View.OnClickListener() {
            @Override public void onClick(View v) { sync(server.getText().toString().trim()); }
        }));
        root.addView(sync);

        // Search and contacts
        final EditText search = new EditText(this);
        search.setHint("Search contacts");
        root.addView(search);
        final TextView family = Ui.text(this, "Family", 20);
        family.setOnLongClickListener(new View.OnLongClickListener() {
            @Override public boolean onLongClick(View v) {
                root.addView(Ui.button(me, "Rename", new View.OnClickListener() {
                    @Override public void onClick(View w) { status.setText("Renaming Family"); }
                }), root.indexOfChild(family) + 1);
                return true;
            }
        });
        root.addView(family);
        contacts = new LinearLayout(this);
        contacts.setOrientation(LinearLayout.VERTICAL);
        root.addView(contacts);
        show("");
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int a, int b, int c) {}
            @Override public void onTextChanged(CharSequence s, int a, int b, int c) {}
            @Override public void afterTextChanged(Editable s) { show(s.toString()); }
        });

        ScrollView scroll = new ScrollView(this);
        scroll.addView(root);
        setContentView(scroll);
        watchNetwork();
        state(getIntent());
        Log.i(TAG, "started");
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        state(intent);
    }

    private EditText server;

    private void state(Intent intent) {
        // samplecalls://main?server=http://10.0.2.2:18766 points Sync at another server on the
        // computer running the tests (a mock server); nothing else, so a link can't send the
        // app's requests elsewhere.
        android.net.Uri link = intent == null ? null : intent.getData();
        String to = link == null ? null : link.getQueryParameter("server");
        if (to != null && to.matches("http://(10\\.0\\.2\\.2|127\\.0\\.0\\.1|localhost)(:\\d+)?")) {
            server.setText(to);
            Log.i(TAG, "server: " + to);
        }
        String s = intent == null ? null : intent.getStringExtra("state");
        if (s != null) {
            status.setText(s);
            Log.i(TAG, "state: " + s);
        }
    }

    private void show(String query) {
        contacts.removeAllViews();
        final Context me = this;
        int shown = 0;
        for (final String name : CONTACTS) {
            if (!name.toLowerCase().contains(query.trim().toLowerCase())) continue;
            TextView row = Ui.text(this, name, 20);
            row.setPadding(0, 28, 0, 28);
            row.setOnClickListener(new View.OnClickListener() {
                @Override public void onClick(View v) {
                    startActivity(new Intent(me, ContactActivity.class).putExtra("name", name));
                }
            });
            contacts.addView(row);
            shown++;
        }
        if (shown == 0) contacts.addView(Ui.text(this, "No contacts found", 18));
    }

    private void watchNetwork() {
        final ConnectivityManager cm = getSystemService(ConnectivityManager.class);
        cm.registerDefaultNetworkCallback(new ConnectivityManager.NetworkCallback() {
            @Override public void onAvailable(Network n) { online(true); }
            @Override public void onLost(Network n) { online(false); }
        });
        online(cm.getActiveNetwork() != null);
    }

    private void online(final boolean on) {
        main.post(new Runnable() {
            @Override public void run() {
                network.setText(on ? "Online" : "Offline");
                Log.i(TAG, on ? "network: online" : "network: offline");
            }
        });
    }

    /** GET <server>/message and show it. */
    private void sync(final String server) {
        sync.setText("Syncing");
        new Thread(new Runnable() {
            @Override public void run() {
                String result;
                try {
                    HttpURLConnection c = (HttpURLConnection) new URL(server + "/message").openConnection();
                    c.setConnectTimeout(5000);
                    c.setReadTimeout(5000);
                    int code = c.getResponseCode();
                    if (code != 200) {
                        result = "Server error " + code;
                    } else {
                        BufferedReader r = new BufferedReader(new InputStreamReader(c.getInputStream(), "UTF-8"));
                        String body = r.readLine();
                        r.close();
                        result = "Message: " + new org.json.JSONObject(body).optString("text", "");
                    }
                } catch (Exception e) {
                    result = "Can't reach the server";
                }
                final String shown = result;
                Log.i(TAG, "sync: " + shown);
                main.post(new Runnable() { @Override public void run() { sync.setText(shown); } });
            }
        }).start();
    }

    /** Rings full screen a second after the screen goes off (or at the deadline, if it stays on). */
    private void ringOnceScreenIsOff(final long deadline) {
        final boolean on = getSystemService(PowerManager.class).isInteractive();
        final boolean wait = on && SystemClock.elapsedRealtime() < deadline;
        main.postDelayed(new Runnable() {
            @Override public void run() {
                if (wait) {
                    ringOnceScreenIsOff(deadline);
                } else {
                    Log.i(TAG, "screen " + (on ? "still on" : "off") + ": ringing now");
                    ring(MainActivity.this, true);
                }
            }
        }, wait ? 250 : 1000);
    }

    private void later(Runnable r) {
        main.postDelayed(r, 2000);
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

    static void ring(Context c, boolean fullScreen) {
        Notification.Builder b = new Notification.Builder(c, "calls")
                .setSmallIcon(android.R.drawable.sym_call_incoming)
                .setContentTitle("Alice is calling")
                .setContentText("Incoming video call")
                .setCategory(Notification.CATEGORY_CALL)
                .setOngoing(true)
                .setContentIntent(open(c, "Opened from the call notification", 10))
                .addAction(new Notification.Action.Builder(null, "Decline", action(c, "decline", 11, false)).build())
                // Answer opens the call screen directly (an activity, not a broadcast trampoline).
                .addAction(new Notification.Action.Builder(null, "Answer", open(c, "In call with Alice", 12)).build());
        if (fullScreen) {
            Intent call = new Intent(c, CallActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            b.setFullScreenIntent(PendingIntent.getActivity(c, 13, call, PendingIntent.FLAG_IMMUTABLE), true);
        }
        c.getSystemService(NotificationManager.class).notify(CALL, b.build());
        Log.i(TAG, fullScreen ? "ringing full screen" : "ringing");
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
