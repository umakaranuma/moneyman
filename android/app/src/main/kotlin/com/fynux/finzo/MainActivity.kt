package com.fynux.finzo

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.telephony.TelephonyManager
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import java.io.File
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private val mediaChannel = "finzo/media_scan"
    private val fileOpenChannel = "finzo/file_open"
    private val downloadsChannel = "finzo/downloads"
    private val smsImportChannel = "finzo/sms_import"

    private val saveDocumentRequest = 4101
    private val openDocumentRequest = 4102
    private var documentResult: MethodChannel.Result? = null
    private var documentBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanFile" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Path is required", null)
                            return@setMethodCallHandler
                        }
                        MediaScannerConnection.scanFile(
                            applicationContext,
                            arrayOf(path),
                            null
                        ) { _, _ -> }
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fileOpenChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openFile" -> {
                        val path = call.argument<String>("path")
                        val uriString = call.argument<String>("uri")
                        try {
                            val uri: Uri
                            val extension: String
                            if (!uriString.isNullOrBlank()) {
                                uri = Uri.parse(uriString)
                                extension = uri.lastPathSegment?.substringAfterLast('.', "")?.lowercase()
                                    ?: ""
                            } else {
                                if (path.isNullOrBlank()) {
                                    result.error("INVALID_PATH", "Path or uri is required", null)
                                    return@setMethodCallHandler
                                }
                                val file = File(path)
                                if (!file.exists()) {
                                    result.error("FILE_NOT_FOUND", "File not found", null)
                                    return@setMethodCallHandler
                                }
                                uri = FileProvider.getUriForFile(
                                    this,
                                    "$packageName.fileprovider",
                                    file
                                )
                                extension = file.extension.lowercase()
                            }

                            val mimeType = when (extension) {
                                "pdf" -> "application/pdf"
                                "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                "xls" -> "application/vnd.ms-excel"
                                else -> "*/*"
                            }

                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, mimeType)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            val chooser = Intent.createChooser(intent, "Open with").apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.error("NO_APP", "No app found to open this file type", null)
                        } catch (e: Exception) {
                            result.error("OPEN_FAILED", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveBytesToDownloads" -> {
                        val fileName = call.argument<String>("fileName")
                        val bytes = call.argument<ByteArray>("bytes")
                        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                        if (fileName.isNullOrBlank() || bytes == null) {
                            result.error("INVALID_ARGS", "fileName and bytes are required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val resolver = applicationContext.contentResolver
                            val collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI
                            val displayName = buildUniqueDownloadsName(fileName, resolver, collection)

                            val values = ContentValues().apply {
                                put(MediaStore.Downloads.DISPLAY_NAME, displayName)
                                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                                put(MediaStore.Downloads.IS_PENDING, 1)
                            }
                            val uri = resolver.insert(collection, values)
                                ?: throw IllegalStateException("Failed to create MediaStore record.")

                            resolver.openOutputStream(uri)?.use { stream ->
                                stream.write(bytes)
                                stream.flush()
                            } ?: throw IllegalStateException("Failed to open output stream.")

                            val completeValues = ContentValues().apply {
                                put(MediaStore.Downloads.IS_PENDING, 0)
                            }
                            resolver.update(uri, completeValues, null, null)

                            val pseudoPath = "/storage/emulated/0/Download/$displayName"
                            result.success(
                                mapOf(
                                    "displayName" to displayName,
                                    "uri" to uri.toString(),
                                    "path" to pseudoPath,
                                )
                            )
                        } catch (e: Exception) {
                            result.error("SAVE_FAILED", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finzo/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "timeZone" -> result.success(TimeZone.getDefault().id)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finzo/home_widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        @Suppress("UNCHECKED_CAST")
                        val values = call.arguments as? Map<String, String>
                        if (values != null) {
                            FinzoWidgetStore.save(applicationContext, values)
                        }
                        result.success(null)
                    }

                    // Asks the launcher to add a widget; the user confirms there.
                    "pin" -> {
                        val type = FinzoWidgetStore.providers[call.arguments as? String]
                        val manager = AppWidgetManager.getInstance(applicationContext)
                        when {
                            type == null -> result.error("unknown", "Unknown widget", null)
                            Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                                manager == null ||
                                !manager.isRequestPinAppWidgetSupported -> result.success("unsupported")
                            else -> {
                                val asked = manager.requestPinAppWidget(
                                    ComponentName(applicationContext, type),
                                    null,
                                    null,
                                )
                                result.success(if (asked) "requested" else "failed")
                            }
                        }
                    }

                    "placed" -> result.success(FinzoWidgetStore.placed(applicationContext))

                    else -> result.notImplemented()
                }
            }

        // Backup files, saved and opened wherever the user chooses.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finzo/documents")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save" -> {
                        val fileName = call.argument<String>("fileName")
                        val bytes = call.argument<ByteArray>("bytes")
                        if (fileName.isNullOrBlank() || bytes == null) {
                            result.error("INVALID_ARGS", "fileName and bytes are required", null)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, fileName)
                        pickDocument(saveDocumentRequest, intent, result, bytes)
                    }

                    "open" -> {
                        // Not narrowed to JSON: some file apps do not label it.
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        pickDocument(openDocumentRequest, intent, result, null)
                    }

                    else -> result.notImplemented()
                }
            }

        // Bank message import. Only the two SMS calls need a permission.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsImportChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "telephonyCountries" -> {
                        val telephony =
                            getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
                        result.success(
                            mapOf(
                                "sim" to telephony?.simCountryIso,
                                "network" to telephony?.networkCountryIso,
                            )
                        )
                    }

                    "takeSharedTexts" -> result.success(SharedTexts.takeAll())

                    "setShareTargetEnabled" -> {
                        setShareTargetEnabled(call.arguments == true)
                        result.success(null)
                    }

                    "smsSenders" -> {
                        val since = call.argument<Number>("since")?.toLong() ?: 0L
                        readingSms(result) { SmsInbox.senders(applicationContext, since) }
                    }

                    "readSms" -> {
                        val since = call.argument<Number>("since")?.toLong() ?: 0L
                        val until = call.argument<Number>("until")?.toLong() ?: Long.MAX_VALUE
                        val senders = call.argument<List<String>>("senders").orEmpty()
                        readingSms(result) {
                            SmsInbox.read(applicationContext, senders, since, until)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun pickDocument(
        request: Int,
        intent: Intent,
        result: MethodChannel.Result,
        bytes: ByteArray?,
    ) {
        if (documentResult != null) {
            result.error("BUSY", "A file is already being picked", null)
            return
        }
        documentResult = result
        documentBytes = bytes
        try {
            startActivityForResult(intent, request)
        } catch (e: ActivityNotFoundException) {
            documentResult = null
            documentBytes = null
            result.error("NO_APP", "No app found to pick a file", null)
        }
    }

    @Deprecated("FlutterActivity does not offer the newer result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != saveDocumentRequest && requestCode != openDocumentRequest) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = documentResult ?: return
        val bytes = documentBytes
        documentResult = null
        documentBytes = null

        val uri = data?.data
        val saving = requestCode == saveDocumentRequest
        if (resultCode != RESULT_OK || uri == null) {
            result.success(if (saving) false else null)
            return
        }
        Thread {
            val outcome = runCatching<Any> {
                if (saving) {
                    // "wt" truncates a file the user chose to overwrite.
                    contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes!!) }
                    true
                } else {
                    contentResolver.openInputStream(uri)!!.use { it.readBytes() }
                }
            }
            runOnUiThread {
                outcome.fold(
                    { result.success(it) },
                    { result.error("FILE_FAILED", it.message, null) },
                )
            }
        }.start()
    }

    /** Runs [read] off the main thread, if the user has allowed SMS access. */
    private fun readingSms(result: MethodChannel.Result, read: () -> Any) {
        if (checkSelfPermission(Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED) {
            result.error("NO_PERMISSION", "SMS access is not allowed", null)
            return
        }
        Thread {
            val outcome = runCatching(read)
            runOnUiThread {
                outcome.fold(
                    { result.success(it) },
                    { result.error("READ_FAILED", it.message, null) },
                )
            }
        }.start()
    }

    private fun setShareTargetEnabled(enabled: Boolean) {
        val target = ComponentName(this, ShareReceiverActivity::class.java)
        val state = if (enabled) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        } else {
            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        }
        if (packageManager.getComponentEnabledSetting(target) != state) {
            packageManager.setComponentEnabledSetting(target, state, PackageManager.DONT_KILL_APP)
        }
    }

    private fun buildUniqueDownloadsName(
        baseName: String,
        resolver: android.content.ContentResolver,
        collection: Uri
    ): String {
        var candidate = baseName
        var index = 1
        while (downloadNameExists(candidate, resolver, collection)) {
            candidate = "$baseName($index)"
            index++
        }
        return candidate
    }

    private fun downloadNameExists(
        displayName: String,
        resolver: android.content.ContentResolver,
        collection: Uri
    ): Boolean {
        val projection = arrayOf(MediaStore.Downloads._ID)
        val selection = "${MediaStore.Downloads.DISPLAY_NAME} = ?"
        val selectionArgs = arrayOf(displayName)
        resolver.query(collection, projection, selection, selectionArgs, null).use { cursor ->
            return cursor != null && cursor.moveToFirst()
        }
    }
}

