package com.fynux.finzo

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/** Text shared to Finzo, held in memory until the app collects it. */
internal object SharedTexts {
    private const val MAX_LENGTH = 20_000
    private const val MAX_WAITING = 20
    private val waiting = mutableListOf<String>()

    @Synchronized
    fun add(text: String) {
        if (waiting.size >= MAX_WAITING) waiting.removeAt(0)
        waiting.add(text.take(MAX_LENGTH))
    }

    @Synchronized
    fun takeAll(): List<String> = waiting.toList().also { waiting.clear() }
}

/**
 * Receives text shared from another app and brings Finzo forward. It has no
 * screen of its own, so MainActivity stays the only Flutter activity: a second
 * one would open the same database twice.
 */
class ShareReceiverActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) forward(intent)
        finish()
    }

    private fun forward(shared: Intent?) {
        if (shared?.action != Intent.ACTION_SEND) return
        // Extras come from another app and may not unpack.
        val text = runCatching {
            shared.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()
        }.getOrNull()
        if (text.isNullOrEmpty()) return

        SharedTexts.add(text)
        startActivity(
            Intent(this, MainActivity::class.java).apply {
                action = Intent.ACTION_MAIN
                addCategory(Intent.CATEGORY_LAUNCHER)
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
        )
    }
}
