package dev.tapnaut.samplecalls;

import android.content.Context;
import android.view.View;
import android.widget.Button;
import android.widget.TextView;

/** Small helpers to build the screens in code (no layout files, no lambdas: android.jar alone). */
final class Ui {
    private Ui() {}

    static TextView text(Context c, String s, float size) {
        TextView t = new TextView(c);
        // The theme's primary text colour: the default grey measured about 4.2:1 against the
        // background (check_accessibility, Android run #33), under the 4.5:1 text should have.
        t.setTextAppearance(android.R.style.TextAppearance_DeviceDefault_Medium);
        t.setText(s);
        t.setTextSize(size);
        t.setPadding(0, 12, 0, 12);
        return t;
    }

    static Button button(Context c, String s, View.OnClickListener click) {
        Button b = new Button(c);
        b.setText(s);
        b.setOnClickListener(click);
        return b;
    }
}
