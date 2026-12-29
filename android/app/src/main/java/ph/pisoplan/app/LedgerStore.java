package ph.pisoplan.app;

import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

final class LedgerStore {
    // Serialize receiver work with saves so stale schedules cannot win a race.
    static final ExecutorService worker = Executors.newSingleThreadExecutor();
    static final int LIMIT = 12_000_000;

    private static SQLiteDatabase open(Context context) {
        SQLiteDatabase db = context.openOrCreateDatabase("pisoplan.db", Context.MODE_PRIVATE, null);
        db.execSQL("CREATE TABLE IF NOT EXISTS ledger (part INTEGER PRIMARY KEY, data TEXT NOT NULL)");
        return db;
    }

    static String read(Context context) {
        StringBuilder out = new StringBuilder();
        try (SQLiteDatabase db = open(context);
             Cursor rows = db.rawQuery("SELECT data FROM ledger ORDER BY part", null)) {
            while (rows.moveToNext()) out.append(rows.getString(0));
        }
        return out.length() == 0 ? null : out.toString();
    }

    static String legacy(Context context) {
        return Reminder.prefs(context).getString("data", null);
    }

    static void write(Context context, String raw) throws IOException {
        if (raw.isEmpty() || raw.getBytes(StandardCharsets.UTF_8).length > LIMIT)
            throw new IOException("Invalid ledger size");
        try (SQLiteDatabase db = open(context)) {
            db.beginTransaction();
            try {
                db.execSQL("DELETE FROM ledger");
                // Keep each row below Android's cursor window, including Unicode notes.
                for (int i = 0; i < raw.length();) {
                    int end = Math.min(i + 100000, raw.length());
                    if (Character.isHighSurrogate(raw.charAt(end - 1))) end--;
                    if (end == i) throw new IOException("Incomplete character");
                    db.execSQL("INSERT INTO ledger(data) VALUES (?)", new Object[]{raw.substring(i, end)});
                    i = end;
                }
                db.setTransactionSuccessful();
            } finally {
                db.endTransaction();
            }
        }
        // Remove the previous copy only after the SQLite transaction commits.
        Reminder.prefs(context).edit().remove("data").apply();
    }
}
