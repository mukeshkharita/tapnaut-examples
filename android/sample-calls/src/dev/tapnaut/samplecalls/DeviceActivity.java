package dev.tapnaut.samplecalls;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.widget.LinearLayout;
import android.widget.TextView;

/** The phone as the app sees it: the link that opened this screen, a permission, the location,
 *  dark mode, text size, language and orientation. Opened by samplecalls://device?from=... */
public class DeviceActivity extends Activity implements LocationListener {
    private TextView link, camera, location, dark, size, language, orientation, photo;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 96, 48, 48);
        root.addView(Ui.text(this, "Device", 24));
        orientation = add(root);  // first: in landscape the screen is short
        link = add(root);
        camera = add(root);
        location = add(root);
        dark = add(root);
        size = add(root);
        language = add(root);
        photo = add(root);
        android.widget.ScrollView scroll = new android.widget.ScrollView(this);
        scroll.addView(root);
        setContentView(scroll);
        Uri data = getIntent().getData();
        String from = data == null ? null : data.getQueryParameter("from");
        link.setText("Opened by link: " + (from == null ? "no" : from));
        Log.i(MainActivity.TAG, "device screen opened by link " + data);
    }

    private TextView add(LinearLayout root) {
        TextView t = Ui.text(this, "", 18);
        root.addView(t);
        return t;
    }

    @Override
    protected void onResume() {
        super.onResume();
        Configuration c = getResources().getConfiguration();
        boolean cam = checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED;
        camera.setText("Camera: " + (cam ? "allowed" : "denied"));
        boolean night = (c.uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        dark.setText("Dark mode: " + (night ? "on" : "off"));
        size.setText(String.format(java.util.Locale.ROOT, "Text size: %.2f", c.fontScale));
        language.setText("Language: " + c.getLocales().get(0).toLanguageTag());
        orientation.setText("Orientation: "
                + (c.orientation == Configuration.ORIENTATION_LANDSCAPE ? "landscape" : "portrait"));
        photo.setText("Newest photo: " + newestPhoto());
        if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
            location.setText("Location: not allowed");
            return;
        }
        LocationManager lm = (LocationManager) getSystemService(Context.LOCATION_SERVICE);
        Location last = lm.getLastKnownLocation(LocationManager.GPS_PROVIDER);
        show(last);
        lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 0, 0, this);
    }

    /** The file name of the newest picture in the gallery, for the add_media step. */
    private String newestPhoto() {
        String permission = android.os.Build.VERSION.SDK_INT >= 33
                ? "android.permission.READ_MEDIA_IMAGES" : Manifest.permission.READ_EXTERNAL_STORAGE;
        if (checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) return "not allowed";
        try (android.database.Cursor c = getContentResolver().query(
                android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                new String[] {android.provider.MediaStore.Images.Media.DISPLAY_NAME}, null, null,
                android.provider.MediaStore.Images.Media.DATE_ADDED + " DESC")) {
            return c != null && c.moveToFirst() ? c.getString(0) : "none";
        }
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
            ((LocationManager) getSystemService(Context.LOCATION_SERVICE)).removeUpdates(this);
        }
    }

    private void show(Location l) {
        location.setText(l == null ? "Location: unknown"
                : String.format(java.util.Locale.ROOT, "Location: %.4f, %.4f", l.getLatitude(), l.getLongitude()));
    }

    @Override
    public void onLocationChanged(Location l) {
        show(l);
    }

    // Before API 30 these weren't default methods: keep them for API 26.
    @Override
    public void onStatusChanged(String provider, int status, Bundle extras) {}

    @Override
    public void onProviderEnabled(String provider) {}

    @Override
    public void onProviderDisabled(String provider) {}
}
