package ph.pisoplan.app;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.graphics.*;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.webkit.*;
import android.widget.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;

public class MainActivity extends Activity {
    WebView web;
    private static final String ALERT="android.permission.POST_NOTIFICATIONS";
    private static final int WRITE=70, READ=71;
    private void js(String code) {
        if(web!=null) web.evaluateJavascript(code,null);
    }
    private void message(String msg) {
        Toast.makeText(this,msg,Toast.LENGTH_LONG).show();
    }
    private void ask() {
        if (Build.VERSION.SDK_INT>=33 && checkSelfPermission(ALERT)!=PackageManager.PERMISSION_GRANTED
                && !Reminder.prefs(this).getBoolean("asked",false)) {
            Reminder.prefs(this).edit().putBoolean("asked",true).apply();
            requestPermissions(new String[]{ALERT},42);
        } else {
            try {startActivity(new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE,getPackageName()));}
            catch(Exception e){message("Open Android settings to enable PisoPlan notifications.");}
        }
    }
    private void pick(boolean write) {
        Intent intent=new Intent(write?Intent.ACTION_CREATE_DOCUMENT:Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE).setType(write?"application/json":"*/*");
        if(write) intent.putExtra(Intent.EXTRA_TITLE,"PisoPlan-"+java.time.LocalDate.now()+".json");
        try { startActivityForResult(intent,write?WRITE:READ); }
        catch(Exception e){message("No document picker available.");}
    }
    public final class Device {
        @JavascriptInterface public String load(){return Reminder.prefs(MainActivity.this).getString("data","");}
        @JavascriptInterface public boolean save(String raw,boolean restore) {
            return raw.getBytes(StandardCharsets.UTF_8).length<=12000000 && Reminder.refresh(MainActivity.this,raw,restore);
        }
        @JavascriptInterface public boolean notifications(){return Reminder.enabled(MainActivity.this);}
        @JavascriptInterface public void testAlert(){
            runOnUiThread(()->{
                if(!Reminder.enabled(MainActivity.this)){ask();return;}
                NotificationManager nm=getSystemService(NotificationManager.class);
                nm.createNotificationChannel(new NotificationChannel(Reminder.CHANNEL,"Monthly budgets",NotificationManager.IMPORTANCE_DEFAULT));
                Notification n=new Notification.Builder(MainActivity.this,Reminder.CHANNEL)
                    .setSmallIcon(R.drawable.notify).setContentTitle("PisoPlan test reminder")
                    .setContentText("Your monthly budget alerts will appear here.")
                    .setAutoCancel(true).setTimeoutAfter(60000L).build();
                try{nm.notify(99,n);}catch(SecurityException e){ask();}
            });
        }
        @JavascriptInterface public void enable(){runOnUiThread(()->ask());}
        @JavascriptInterface public void file(boolean write){runOnUiThread(()->pick(write));}
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Reminder.refresh(this,null,false);
        FrameLayout host=new FrameLayout(this);
        host.setBackgroundColor(0xfff6f7fb);
        if (Build.VERSION.SDK_INT>=35) {
            getWindow().setDecorFitsSystemWindows(false);
            host.setOnApplyWindowInsetsListener((v,i)->{
                Insets x=i.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout()|WindowInsets.Type.ime());
                v.setPadding(x.left,x.top,x.right,x.bottom);
                return WindowInsets.CONSUMED;
            });
        }
        if(WebView.getCurrentWebViewPackage()==null) {
            TextView unavailable=new TextView(this);
            unavailable.setText("PisoPlan needs Android System WebView. Install or enable it in your device settings and reopen the app.");
            unavailable.setTextSize(18);
            unavailable.setPadding(50,70,50,50);
            setContentView(unavailable);
            return;
        }
        web=new WebView(this);
        host.addView(web,new FrameLayout.LayoutParams(-1,-1));
        setContentView(host);
        WebSettings s=web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setBlockNetworkLoads(true);
        web.setWebChromeClient(new WebChromeClient());
        web.setWebViewClient(new WebViewClient(){
            public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest request){return true;}
        });
        web.addJavascriptInterface(new Device(),"Piso");
        web.loadUrl("file:///android_asset/index.html"+("ph.pisoplan.BUDGETS".equals(getIntent().getAction())?"#budgets":""));
        if (Build.VERSION.SDK_INT>=33) getOnBackInvokedDispatcher().registerOnBackInvokedCallback(0,()->handleBack());
    }
    private void handleBack(){
        if(web==null){finish();return;}
        web.evaluateJavascript("window.goBack && goBack()",v->{if (!"true".equals(v)) moveTaskToBack(true);});
    }
    @Override public void onBackPressed(){handleBack();}
    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        if ("ph.pisoplan.BUDGETS".equals(intent.getAction())) js("window.openBudgets && openBudgets()");
    }
    @Override public void onRequestPermissionsResult(int request,String[] names,int[] result) {
        super.onRequestPermissionsResult(request,names,result);
        js("window.refresh && refresh()");
    }
    @Override protected void onResume(){super.onResume();js("window.refresh && refresh()");}
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(result!=RESULT_OK || data==null || data.getData()==null) return;
        android.net.Uri uri=data.getData();
        if (!"content".equals(uri.getScheme())) {message("Please select a local document.");return;}
        new Thread(()->{
            try {
                if(request==WRITE) {
                    String raw=Reminder.prefs(this).getString("data","");
                    try(OutputStream out=getContentResolver().openOutputStream(uri,"wt")){
                        out.write(raw.getBytes(StandardCharsets.UTF_8));
                    }
                    runOnUiThread(()->message("Backup saved."));
                } else if(request==READ) {
                    ByteArrayOutputStream buf=new ByteArrayOutputStream();
                    try(InputStream in=getContentResolver().openInputStream(uri)){
                        int n; byte[] chunk=new byte[16384];
                        while((n=in.read(chunk))!=-1){
                            if(buf.size()+n>12000000) throw new IOException();
                            buf.write(chunk,0,n);
                        }
                    }
                    String q=JSONObject.quote(buf.toString("UTF-8")).replace("\u2028","\\u2028").replace("\u2029","\\u2029");
                    runOnUiThread(()->js("receiveBackup("+q+")"));
                }
            } catch(Exception e){runOnUiThread(()->message("Could not open or save that document. Try another file."));}
        }).start();
    }
}
