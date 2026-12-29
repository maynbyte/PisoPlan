package ph.pisoplan.app;
import android.app.*;
import android.content.*;
import android.graphics.Color;
import java.time.*;
import java.util.Locale;
import org.json.*;

public final class Reminder extends BroadcastReceiver {
    static final String CHANNEL="monthly";
    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("piso", Context.MODE_PRIVATE);
    }
    static boolean enabled(Context c) {
        NotificationManager nm=c.getSystemService(NotificationManager.class);
        NotificationChannel channel=nm.getNotificationChannel(CHANNEL);
        return nm.areNotificationsEnabled() && (channel==null || channel.getImportance()!=0);
    }
    static long amount(JSONObject cat, String month) throws JSONException {
        JSONObject plans=cat.getJSONObject("plans");
        String key="";
        for (java.util.Iterator<String> it=plans.keys(); it.hasNext();) {
            String k=it.next();
            if (k.compareTo(month)<=0 && k.compareTo(key)>0) key=k;
        }
        return plans.optLong(key,0);
    }
    // Save the next local occurrence separately so that opening the app while an
    // inexact alarm is delayed cannot silently skip this month's reminder.
    static synchronized boolean refresh(Context c,String updated,boolean reset) {
        SharedPreferences p=prefs(c);
        try {
            String raw=updated!=null ? updated : LedgerStore.read(c);
            if (raw==null) raw=LedgerStore.legacy(c);
            if (raw==null || raw.isEmpty()) return true;
            NotificationManager nm=c.getSystemService(NotificationManager.class);
            nm.createNotificationChannel(new NotificationChannel(CHANNEL,"Monthly budgets",NotificationManager.IMPORTANCE_DEFAULT));
            JSONArray cats=new JSONObject(raw).getJSONArray("cats");
            JSONObject before=new JSONObject(p.getString("next","{}")), after=new JSONObject();
            ZonedDateTime now=ZonedDateTime.now();
            long earliest=Long.MAX_VALUE;
            for (int i=0;i<cats.length();i++) {
                JSONObject cat=cats.getJSONObject(i);
                String id=cat.getString("id");
                JSONObject rem=cat.optJSONObject("rem");
                if (rem==null) continue;
                int day=rem.getInt("day");
                String time=rem.getString("time"), key=id+"@"+day+"@"+time;
                long when=reset ? 0 : before.optLong(key,0);
                if (when!=0 && when<=now.toInstant().toEpochMilli()) {
                    ZonedDateTime due=Instant.ofEpochMilli(when).atZone(now.getZone());
                    long cents=amount(cat,YearMonth.from(due).toString());
                    if (cents>0 && enabled(c) && due.plusDays(2).isAfter(now)) {
                        String body=String.format(Locale.US,"Set aside ₱%,.2f for %s this month.",cents/100.0,cat.getString("name"));
                        PendingIntent tap=PendingIntent.getActivity(c,0,new Intent(c,MainActivity.class)
                            .setAction("ph.pisoplan.BUDGETS").addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),
                            PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
                        Notification n=new Notification.Builder(c,CHANNEL).setSmallIcon(R.drawable.notify)
                            .setContentTitle("Monthly budget • "+cat.getString("name"))
                            .setColor(Color.rgb(81,68,215)).setStyle(new Notification.BigTextStyle().bigText(body))
                            .setContentText(body).setVisibility(Notification.VISIBILITY_PRIVATE)
                            .setAutoCancel(true).setContentIntent(tap).build();
                        try { nm.notify(id,1,n); } catch (SecurityException ignored) {}
                    }
                    when=0;
                }
                if (when==0) when=Schedule.next(now,day,time).toInstant().toEpochMilli();
                after.put(key,when);
                earliest=Math.min(when,earliest);
            }
            AlarmManager am=c.getSystemService(AlarmManager.class);
            PendingIntent pi=PendingIntent.getBroadcast(c,1,new Intent(c,Reminder.class),
                    PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
            if (earliest==Long.MAX_VALUE) am.cancel(pi);
            else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,earliest,pi);
            SharedPreferences.Editor edit=p.edit().putString("next",after.toString());
            return edit.commit();
        } catch(Exception e) { return false; }
    }
    public void onReceive(Context c,Intent i) {
        String a=i.getAction();
        PendingResult pending=goAsync();
        LedgerStore.worker.execute(() -> {
            try {
                refresh(c.getApplicationContext(),null,
                    Intent.ACTION_TIMEZONE_CHANGED.equals(a)||Intent.ACTION_TIME_CHANGED.equals(a));
            } finally { pending.finish(); }
        });
    }
}
