package com.kairo.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Keeps API keys encrypted with a key that never leaves Android's Keystore. Never log a value here. */
class SecretChannel(context: Context, flutterEngine: FlutterEngine) {
    private companion object {
        const val ALIAS = "kairo_secrets"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val IV_BYTES = 12
    }

    private val saved = context.applicationContext.getSharedPreferences("kairo_secrets", Context.MODE_PRIVATE)
    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    init {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kairo.app/secrets").setMethodCallHandler { call, result ->
            val name = call.argument<String>("name")
            if (name == null || call.method !in setOf("read", "write")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val value = call.argument<String>("value").orEmpty()
            // The Keystore can be slow, so keep it off the UI thread.
            worker.execute {
                try {
                    val answer = if (call.method == "read") read(name) else write(name, value)
                    mainHandler.post { result.success(answer) }
                } catch (e: Exception) {
                    mainHandler.post { result.error("SECRET_ERROR", e.javaClass.simpleName, null) }
                }
            }
        }
    }

    private fun read(name: String): String? {
        val bytes = Base64.decode(saved.getString(name, null) ?: return null, Base64.NO_WRAP)
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, IV_BYTES))
        cipher.updateAAD(name.toByteArray())
        return String(cipher.doFinal(bytes, IV_BYTES, bytes.size - IV_BYTES))
    }

    private fun write(name: String, value: String): Boolean {
        if (value.isEmpty()) return saved.edit().remove(name).commit()
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD(name.toByteArray())
        val bytes = cipher.iv + cipher.doFinal(value.toByteArray())
        return saved.edit().putString(name, Base64.encodeToString(bytes, Base64.NO_WRAP)).commit()
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build()
            )
            generateKey()
        }
    }
}
