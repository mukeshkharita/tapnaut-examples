package dev.tapnaut.samplecalls;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.RemoteInput;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.util.Log;

/** Decline and Reply, from the notifications' buttons. */
public class Actions extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent intent) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if ("decline".equals(intent.getAction())) {
            nm.cancel(MainActivity.CALL);
            Log.i(MainActivity.TAG, "declined");
        } else if ("reply".equals(intent.getAction())) {
            Bundle results = RemoteInput.getResultsFromIntent(intent);
            CharSequence text = results == null ? null : results.getCharSequence("reply");
            Log.i(MainActivity.TAG, "reply=" + text);
            MainActivity.channels(c);
            nm.notify(MainActivity.MESSAGE, new Notification.Builder(c, "messages")
                    .setSmallIcon(android.R.drawable.sym_action_chat)
                    .setContentTitle("Alice")
                    .setContentText("Replied: " + text)
                    .setContentIntent(MainActivity.open(c, "Opened from the reply", 22))
                    .build());
        }
    }
}
