package com.kairo.app

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    companion object {
        private const val CONFIRM_IDENTITY = 4107
    }

    private var onIdentity: ((String) -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WellbeingChannel(this, flutterEngine)
        FinanceChannel(this, flutterEngine)
        SecretChannel(this, flutterEngine)
    }

    /** Shows the phone's own PIN, pattern or fingerprint screen. Answers "ok", "cancelled" or "none" (no lock set). */
    fun confirmIdentity(answer: (String) -> Unit) {
        val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        @Suppress("DEPRECATION") // The replacement needs an extra library; this covers every version we support
        val intent = if (keyguard.isDeviceSecure) keyguard.createConfirmDeviceCredentialIntent("Money", "Unlock to see your money") else null
        if (intent == null) {
            answer("none")
            return
        }
        onIdentity?.invoke("cancelled")
        onIdentity = answer
        @Suppress("DEPRECATION")
        startActivityForResult(intent, CONFIRM_IDENTITY)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == CONFIRM_IDENTITY) {
            onIdentity?.invoke(if (resultCode == Activity.RESULT_OK) "ok" else "cancelled")
            onIdentity = null
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }
}
