package com.spendtrack.spendtrack

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPI_CHANNEL = "com.spendtrack/upi"
        private const val UPDATER_CHANNEL = "com.spendtrack/updater"
        private val PREFERRED_UPI_PACKAGES = listOf(
            "com.google.android.apps.nbu.paisa.user", // Google Pay
            "com.phonepe.app",                        // PhonePe
            "net.one97.paytm",                        // Paytm
            "in.org.npci.upiapp",                     // BHIM
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPI_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledUpiApps" -> {
                        result.success(queryInstalledUpiApps())
                    }
                    "launchUpiIntent" -> {
                        val uriString = call.argument<String>("uri")
                        val packageName = call.argument<String>("packageName")
                        if (uriString.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            result.success(launchUpiIntent(uriString, packageName))
                        }
                    }
                    "openUpiApp" -> {
                        val packageName = call.argument<String>("packageName")
                        if (packageName.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            result.success(openAppPackage(packageName))
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.success("error")
                        } else {
                            result.success(installApk(filePath))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun queryInstalledUpiApps(): List<Map<String, String>> {
        val pm = packageManager
        val probeIntent = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay"))
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(
                probeIntent,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(probeIntent, PackageManager.MATCH_DEFAULT_ONLY)
        }

        val seen = linkedMapOf<String, String>()
        for (info in resolved) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (!seen.containsKey(pkg)) {
                val label = info.loadLabel(pm)?.toString()?.trim().orEmpty()
                seen[pkg] = if (label.isNotEmpty()) label else pkg
            }
        }

        val sortedEntries = seen.entries.sortedWith(
            compareBy<Map.Entry<String, String>> { entry ->
                val idx = PREFERRED_UPI_PACKAGES.indexOf(entry.key)
                if (idx >= 0) idx else PREFERRED_UPI_PACKAGES.size
            }.thenBy { it.value.lowercase() },
        )

        return sortedEntries.map { (pkg, label) ->
            mapOf("packageName" to pkg, "appName" to label)
        }
    }

    private fun launchUpiIntent(uriString: String, packageName: String?): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uriString)).apply {
                if (!packageName.isNullOrBlank()) {
                    setPackage(packageName)
                }
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openAppPackage(packageName: String): Boolean {
        return try {
            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
                ?: return false
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(launchIntent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun installApk(filePath: String): String {
        return try {
            val apkFile = File(filePath)
            if (!apkFile.exists()) return "file_missing"

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                val settingsIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(settingsIntent)
                return "needs_permission"
            }

            val apkUri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                apkFile,
            )
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(apkUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(installIntent)
            "launched"
        } catch (_: Exception) {
            "error"
        }
    }
}
