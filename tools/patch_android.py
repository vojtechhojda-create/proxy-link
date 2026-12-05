#!/usr/bin/env python3
"""
Upraví android/ vytvořené příkazem `flutter create`: minSdk 33, oprávnění, share target, FlutterFragmentActivity.
Spouští se z kořene repozitáře po flutter create (lokálně i v GitHub Actions). Je idempotentní.
Oprávnění (minimální sada, zdůvodnění také v docs/android.md):
  INTERNET                                tcp sokety v místní síti, čtení GitHubu po akci uživatele
  CAMERA                                  čtení QR kódu
  USE_BIOMETRIC                           systémové biometrické ověření (otisk prstu)
  FOREGROUND_SERVICE                      služba na pozadí po dobu připojení
  FOREGROUND_SERVICE_CONNECTED_DEVICE     typ služby connectedDevice (android 14+)
  CHANGE_NETWORK_STATE                    android 14 vyžaduje pro typ connectedDevice aspoň jedno z vyjmenovaných oprávnění
  POST_NOTIFICATIONS                      trvalé upozornění služby (android 13+)
"""
import glob, pathlib, re, sys

root = pathlib.Path("android")
if not root.exists():
    sys.exit("chybí složka android/ (spusť nejdřív flutter create)")


def edit(path, fn):
    p = pathlib.Path(path); t = p.read_text(encoding="utf-8"); n = fn(t)
    if n != t: p.write_text(n, encoding="utf-8"); print("upraveno:", path)
    else: print("beze změny:", path)


# 1) minSdk 33
gradle = glob.glob("android/app/build.gradle*")
assert gradle, "build.gradle nenalezen"
def min_sdk(t):
    n = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 33", t)
    n = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 33", n)
    assert re.search(r"minSdk(Version)?\s*=?\s*33", n), "minSdk 33 se nepodařilo nastavit"
    return n
def ndk(t):
    if "ndkVersion" in t:
        return re.sub(r"ndkVersion\s*=?\s*[^\n]+", 'ndkVersion = "27.0.12077973"', t)
    return re.sub(r"(android\s*\{)", r'\1\n    ndkVersion = "27.0.12077973"', t, count=1)
edit(gradle[0], min_sdk)
edit(gradle[0], ndk)
<<<<<<< HEAD:tools/patch_android.py

# 1b) receive_sharing_intent: Java 1.8 vs. Kotlin 17 shodí build ("Inconsistent JVM-target compatibility")
GRADLE_PROPS = "android/gradle.properties"
def jvm_validation(t):
    key = "kotlin.jvm.target.validation.mode"
    if key in t:
        return t
    return t.rstrip("\n") + "\n" + key + "=warning\n"
edit(GRADLE_PROPS, jvm_validation)
=======
>>>>>>> ab461ef (Oprava buildu: nullable l10n getter, pattern assignmenty, import tokens, NDK):proxy-link/tools/patch_android.py

# 2) manifest
MANIFEST = "android/app/src/main/AndroidManifest.xml"
PERMS = [
    "android.permission.INTERNET",
    "android.permission.CAMERA",
    "android.permission.USE_BIOMETRIC",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_CONNECTED_DEVICE",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.CHANGE_NETWORK_STATE",
]
FILTER = """
            <intent-filter android:label="ProxyLink (v3.0.0)">
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="text/plain"/>
            </intent-filter>
            <intent-filter android:label="ProxyLink (v3.0.0)">
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="*/*"/>
            </intent-filter>
"""
def manifest(t):
    add = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in PERMS if p not in t)
    if add: t = t.replace("<application", add + "    <application", 1)
    if 'android:allowBackup' not in t:
        t = t.replace("<application", '<application\n        android:allowBackup="false"\n        android:fullBackupContent="false"', 1)
    if 'android:launchMode="singleTask"' not in t:
        t = re.sub(r'android:launchMode="[^"]*"', 'android:launchMode="singleTask"', t) if 'android:launchMode' in t \
            else t.replace('<activity', '<activity\n            android:launchMode="singleTask"', 1)
    if "ConnectionService" not in t:
        t = t.replace("</application>", '    <service android:name=".ConnectionService" android:exported="false"\n'
                     '            android:foregroundServiceType="connectedDevice"/>\n    </application>', 1)
    if "android.intent.action.SEND" not in t:
        i = t.index("</activity>"); t = t[:i] + FILTER + "        " + t[i:]
    return t
edit(MANIFEST, manifest)

# 3) MainActivity (FlutterFragmentActivity pro BiometricPrompt + kanál pro službu na pozadí) a ConnectionService
acts = glob.glob("android/app/src/main/**/MainActivity.kt", recursive=True)
assert acts, "MainActivity.kt nenalezena (očekává se kotlin šablona flutter create)"
main = pathlib.Path(acts[0]); pkg = re.search(r"^package\s+([\w.]+)", main.read_text(encoding="utf-8"), re.M).group(1)

MAIN = """package %(pkg)s

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "proxylink/background")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4711)
                        }
                        try {
                            startForegroundService(Intent(this, ConnectionService::class.java))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "stop" -> {
                        stopService(Intent(this, ConnectionService::class.java))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // zavření aplikace uživatelem ukončí i službu (bez aplikace by nic neposlouchalo)
    override fun onDestroy() {
        if (isFinishing) stopService(Intent(this, ConnectionService::class.java))
        super.onDestroy()
    }
}
""" % {"pkg": pkg}

SERVICE = """package %(pkg)s

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder

/** Foreground služba po dobu připojení. Nic nedělá sama, jen drží proces naživu a ukazuje upozornění. */
class ConnectionService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel("proxylink_connection", getString(R.string.proxylink_channel_name), NotificationManager.IMPORTANCE_LOW)
        )
        val open = packageManager.getLaunchIntentForPackage(packageName)
        val pi = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val n = Notification.Builder(this, "proxylink_connection")
            .setContentTitle(getString(R.string.proxylink_service_title))
            .setContentText(getString(R.string.proxylink_service_text))
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(true)
            .setContentIntent(pi)
            .build()
        startForeground(4712, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
        return START_NOT_STICKY
    }
}
""" % {"pkg": pkg}

STRINGS = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="proxylink_channel_name">Připojení</string>
    <string name="proxylink_service_title">ProxyLink</string>
    <string name="proxylink_service_text">Připojeno k zařízení. Služba se po odpojení vypne.</string>
</resources>
"""

def write(path, text):
    p = pathlib.Path(path); p.parent.mkdir(parents=True, exist_ok=True)
    if not p.exists() or p.read_text(encoding="utf-8") != text:
        p.write_text(text, encoding="utf-8"); print("zapsáno:", path)
    else: print("beze změny:", path)

write(main, MAIN)
write(main.parent / "ConnectionService.kt", SERVICE)
write("android/app/src/main/res/values/proxylink_strings.xml", STRINGS)
print("hotovo")
