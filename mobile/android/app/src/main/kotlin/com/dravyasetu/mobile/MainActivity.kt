package com.dravyasetu.mobile

import android.app.AlertDialog
import android.os.Build
import android.util.Log
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val navigationChannelName = "com.dravyasetu.mobile/navigation"
    private var currentRoute = "/"
    private var platformBackCallback: OnBackInvokedCallback? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
    }

    override fun onDestroy() {
        platformBackCallback?.let { callback ->
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                onBackInvokedDispatcher.unregisterOnBackInvokedCallback(callback)
            }
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, navigationChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "setCurrentRoute") {
                    currentRoute = call.arguments as? String ?: "/"
                    Log.i("DravyaBack", "Route set: $currentRoute")
                    updateHomeBackCallback()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() = handleBack()

    @Suppress("DEPRECATION")
    private fun handleBack() {
        Log.i("DravyaBack", "Back at: $currentRoute")
        if (currentRoute == "/home") {
            AlertDialog.Builder(this)
                .setTitle("Exit DravyaSetu?")
                .setMessage("Do you want to exit the app?")
                .setNegativeButton("No", null)
                .setPositiveButton("Yes") { _, _ -> finish() }
                .show()
        } else {
            super.onBackPressed()
        }
    }

    private fun updateHomeBackCallback() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return

        platformBackCallback?.let(onBackInvokedDispatcher::unregisterOnBackInvokedCallback)
        platformBackCallback = null

        if (currentRoute == "/home") {
            platformBackCallback = OnBackInvokedCallback { showExitConfirmation() }
            onBackInvokedDispatcher.registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT + 1,
                platformBackCallback!!,
            )
        }
    }

    private fun showExitConfirmation() {
        AlertDialog.Builder(this)
            .setTitle("Exit DravyaSetu?")
            .setMessage("Do you want to exit the app?")
            .setNegativeButton("No", null)
            .setPositiveButton("Yes") { _, _ -> finish() }
            .show()
    }
}
