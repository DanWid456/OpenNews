package ch.dawisoft.opennews

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "ch.dawisoft.opennews/browser"
        private const val ACTION_CUSTOM_TABS_CONNECTION =
            "android.support.customtabs.action.CustomTabsService"
        private const val EXTRA_SESSION =
            "android.support.customtabs.extra.SESSION"
        private const val EXTRA_TITLE_VISIBILITY =
            "android.support.customtabs.extra.TITLE_VISIBILITY"
        private const val EXTRA_SHARE_MENU_ITEM =
            "android.support.customtabs.extra.SHARE_MENU_ITEM"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listBrowsers" -> result.success(listBrowsers())
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        val pkg = call.argument<String>("package") ?: ""
                        result.success(openUrlInPackage(url, pkg))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun supportsCustomTabs(pkg: String): Boolean {
        val serviceIntent = Intent(ACTION_CUSTOM_TABS_CONNECTION).setPackage(pkg)
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.resolveService(
                serviceIntent,
                PackageManager.ResolveInfoFlags.of(0L)
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.resolveService(serviceIntent, 0)
        }
        return resolved != null
    }

    private fun listBrowsers(): List<Map<String, Any>> {
        val probe = Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com"))
            .addCategory(Intent.CATEGORY_BROWSABLE)
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                probe,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_ALL.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(probe, PackageManager.MATCH_ALL)
        }
        val seen = linkedMapOf<String, Map<String, Any>>()
        for (info in resolved) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (pkg == packageName || pkg == "android" || seen.containsKey(pkg)) continue
            val label = info.loadLabel(packageManager)?.toString()?.trim()
            val display = if (label.isNullOrEmpty()) pkg else label
            seen[pkg] = mapOf(
                "package" to pkg,
                "label" to display,
                "customTabs" to supportsCustomTabs(pkg)
            )
        }
        return seen.values.sortedBy { (it["label"] as String).lowercase() }
    }

    private fun openUrlInPackage(url: String, pkg: String): Boolean {
        if (pkg.isBlank()) return false
        val uri = Uri.parse(url)
        val scheme = uri.scheme?.lowercase()
        if (scheme != "http" && scheme != "https") return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, uri).setPackage(pkg)
            if (supportsCustomTabs(pkg)) {
                val extras = Bundle()
                extras.putBinder(EXTRA_SESSION, null)
                intent.putExtras(extras)
                intent.putExtra(EXTRA_TITLE_VISIBILITY, 1)
                intent.putExtra(EXTRA_SHARE_MENU_ITEM, true)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
