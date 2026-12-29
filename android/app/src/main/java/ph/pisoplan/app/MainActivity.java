package ph.pisoplan.app;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;

public class MainActivity extends FlutterActivity {
    private static final String ALERT = "android.permission.POST_NOTIFICATIONS";
    private static final String BUDGETS = "ph.pisoplan.BUDGETS";
    private static final int SAVE = 70, READ = 71;
    private MethodChannel channel;
    private MethodChannel.Result pending;
    private String export;

    private interface Task { Object run() throws Exception; }

    private void async(MethodChannel.Result reply, Task task) {
        LedgerStore.worker.execute(() -> {
            try {
                Object value = task.run();
                runOnUiThread(() -> reply.success(value));
            } catch (Exception e) {
                runOnUiThread(() -> reply.error("storage", "Unable to read or write local data.", null));
            }
        });
    }

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        channel = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "pisoplan/local");
        channel.setMethodCallHandler((call, result) -> {
            switch (call.method) {
                case "load":
                    async(result, () -> LedgerStore.read(this));
                    break;
                case "legacy":
                    async(result, () -> LedgerStore.legacy(this));
                    break;
                case "store":
                case "restore":
                    async(result, () -> {
                        String raw = (String) call.arguments;
                        LedgerStore.write(this, raw);
                        // Alarm failure is reported separately from a committed save.
                        return Reminder.refresh(this, raw, call.method.equals("restore"));
                    });
                    break;
                case "refresh":
                    async(result, () -> Reminder.refresh(this, null, false));
                    break;
                case "openBudgets":
                    boolean show = BUDGETS.equals(getIntent().getAction());
                    if (show) getIntent().setAction(Intent.ACTION_MAIN);
                    result.success(show);
                    break;
                case "notifications":
                    result.success(Reminder.enabled(this));
                    break;
                case "enable":
                case "test":
                    try {
                        if (call.method.equals("test") && Reminder.enabled(this)) testAlert();
                        else enable();
                        result.success(null);
                    } catch (RuntimeException e) {
                        result.error("permission", "Check Android notification settings.", null);
                    }
                    break;
                case "export":
                case "import":
                    pick(result, (String) call.arguments);
                    break;
                default: result.notImplemented();
            }
        });
    }

    private void enable() {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(ALERT) != PackageManager.PERMISSION_GRANTED
                && !Reminder.prefs(this).getBoolean("asked", false)) {
            Reminder.prefs(this).edit().putBoolean("asked", true).apply();
            requestPermissions(new String[]{ALERT}, 42);
        } else {
            startActivity(new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName()));
        }
    }

    private void testAlert() {
        NotificationManager nm = getSystemService(NotificationManager.class);
        nm.createNotificationChannel(new NotificationChannel(Reminder.CHANNEL, "Monthly budgets",
            NotificationManager.IMPORTANCE_DEFAULT));
        nm.notify(99, new Notification.Builder(this, Reminder.CHANNEL)
            .setSmallIcon(R.drawable.notify).setContentTitle("PisoPlan test reminder")
            .setContentText("Your monthly budget alerts will appear here.")
            .setAutoCancel(true).setTimeoutAfter(60000L).build());
    }

    @Override public void onRequestPermissionsResult(int code, String[] names, int[] results) {
        super.onRequestPermissionsResult(code, names, results);
        if (code == 42 && channel != null) channel.invokeMethod("permissionsChanged", null);
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        if (BUDGETS.equals(intent.getAction()) && channel != null) channel.invokeMethod("budgetTap", null);
    }

    private void pick(MethodChannel.Result result, String raw) {
        if (pending != null) {
            result.error("busy", "Finish the open document first.", null);
            return;
        }
        boolean save = raw != null;
        Intent pick = new Intent(save ? Intent.ACTION_CREATE_DOCUMENT : Intent.ACTION_OPEN_DOCUMENT);
        pick.addCategory(Intent.CATEGORY_OPENABLE).setType(save ? "application/json" : "*/*");
        if (save) pick.putExtra(Intent.EXTRA_TITLE, "PisoPlan-" + LocalDate.now() + ".json");
        pending = result;
        export = raw;
        try {
            startActivityForResult(pick, save ? SAVE : READ);
        } catch (RuntimeException e) {
            pending = null;
            export = null;
            result.error("picker", "No document picker available.", null);
        }
    }

    @Override protected void onActivityResult(int request, int code, Intent data) {
        super.onActivityResult(request, code, data);
        if ((request != SAVE && request != READ) || pending == null) return;
        MethodChannel.Result reply = pending;
        pending = null;
        String raw = export;
        export = null;
        if (code != RESULT_OK || data == null || data.getData() == null) {
            reply.success(null);
            return;
        }
        Uri uri = data.getData();
        async(reply, () -> {
            if (!"content".equals(uri.getScheme())) throw new IOException("Select a document");
            if (request == SAVE) {
                try (OutputStream out = getContentResolver().openOutputStream(uri, "wt")) {
                    out.write(raw.getBytes(StandardCharsets.UTF_8));
                }
                return true;
            }
            try (InputStream in = getContentResolver().openInputStream(uri)) {
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] chunk = new byte[16384];
                int count;
                while ((count = in.read(chunk)) != -1) {
                    if (out.size() + count > LedgerStore.LIMIT) throw new IOException("File exceeds 12 MB");
                    out.write(chunk, 0, count);
                }
                return StandardCharsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(out.toByteArray())).toString();
            }
        });
    }
}
