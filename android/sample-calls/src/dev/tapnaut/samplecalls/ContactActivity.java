package dev.tapnaut.samplecalls;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.widget.LinearLayout;

/** A second screen: one contact. Back returns to the list. */
public class ContactActivity extends Activity {
    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        String name = getIntent().getStringExtra("name");
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 96, 48, 48);
        root.addView(Ui.text(this, "Contact: " + name, 24));
        root.addView(Ui.text(this, name.toLowerCase() + "@example.com", 18));
        setContentView(root);
        Log.i(MainActivity.TAG, "opened contact " + name);
    }
}
