package com.fynux.finzo

import android.content.Context
import android.provider.Telephony

/**
 * Reads the SMS inbox for bank message import. Only builds made with the
 * FINZO_SMS setting declare READ_SMS; the caller checks the permission.
 *
 * Phone numbers are people, so only senders with a name (as companies use) are
 * ever listed or read, and message text is read only for the senders asked for.
 */
internal object SmsInbox {
    private const val MAX_MESSAGES = 1000
    private const val MAX_SENDERS = 50

    private fun isCompany(address: String) = address.any { it.isLetter() }

    /** Company sender names and how many messages each sent. No message text. */
    fun senders(context: Context, since: Long): List<Map<String, Any>> {
        val counts = LinkedHashMap<String, Int>()
        context.contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(Telephony.Sms.ADDRESS),
            "${Telephony.Sms.DATE} >= ?",
            arrayOf(since.toString()),
            "${Telephony.Sms.DATE} DESC",
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val address = cursor.getString(0) ?: continue
                if (isCompany(address)) counts[address] = (counts[address] ?: 0) + 1
            }
        }
        return counts.map { mapOf("address" to it.key, "count" to it.value) }
    }

    /** Messages from [senders] received from [since] up to [until], newest first. */
    fun read(
        context: Context,
        senders: List<String>,
        since: Long,
        until: Long,
    ): List<Map<String, Any>> {
        val wanted = senders.filter(::isCompany).take(MAX_SENDERS)
        if (wanted.isEmpty()) return emptyList()
        val marks = wanted.joinToString(",") { "?" }
        val messages = mutableListOf<Map<String, Any>>()
        context.contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE),
            "${Telephony.Sms.DATE} >= ? AND ${Telephony.Sms.DATE} < ? AND " +
                "${Telephony.Sms.ADDRESS} IN ($marks)",
            (listOf(since.toString(), until.toString()) + wanted).toTypedArray(),
            "${Telephony.Sms.DATE} DESC",
        )?.use { cursor ->
            while (messages.size < MAX_MESSAGES && cursor.moveToNext()) {
                val address = cursor.getString(0) ?: continue
                val body = cursor.getString(1) ?: continue
                messages.add(mapOf("address" to address, "body" to body, "date" to cursor.getLong(2)))
            }
        }
        return messages
    }
}
