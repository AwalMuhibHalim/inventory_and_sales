package com.example.shared_backup_storage

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class SharedBackupStoragePlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var applicationContext: Context? = null
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        channel = MethodChannel(
            binding.binaryMessenger,
            "com.example.inventory_and_sales/shared_backup_storage",
        ).also { it.setMethodCallHandler(this) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val context = applicationContext
        if (context == null) {
            result.error("unavailable", "Penyimpanan backup tidak tersedia.", null)
            return
        }

        executor.execute {
            try {
                when (call.method) {
                    "hasBackup" -> {
                        val exists = findBackupUris(
                            context.contentResolver,
                            BACKUP_FILE_NAME,
                        ).isNotEmpty()
                        mainHandler.post { result.success(exists) }
                    }

                    "saveBackup" -> {
                        val sourcePath = call.argument<String>("sourcePath")
                        val fileName = call.argument<String>("fileName")
                        if (sourcePath == null || fileName != BACKUP_FILE_NAME) {
                            throw IllegalArgumentException("Data file backup tidak valid.")
                        }
                        saveBackup(context, File(sourcePath))
                        mainHandler.post { result.success(null) }
                    }

                    "copyBackupToCache" -> {
                        val cachedPath = copyBackupToCache(context)
                        mainHandler.post { result.success(cachedPath) }
                    }

                    else -> mainHandler.post { result.notImplemented() }
                }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error(
                        "backup_storage_error",
                        error.message ?: "Gagal mengakses file backup bersama.",
                        null,
                    )
                }
            }
        }
    }

    private fun saveBackup(context: Context, source: File) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw IllegalStateException(
                "Penyimpanan backup yang bertahan setelah aplikasi dihapus memerlukan Android 10 atau lebih baru.",
            )
        }

        val resolver = context.contentResolver
        val collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI
        val stagingName = ".$BACKUP_FILE_NAME.pending"
        findBackupUris(resolver, stagingName).forEach { resolver.delete(it, null, null) }

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, stagingName)
            put(MediaStore.MediaColumns.MIME_TYPE, "application/octet-stream")
            put(MediaStore.MediaColumns.RELATIVE_PATH, BACKUP_DIRECTORY)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(collection, values)
            ?: throw IllegalStateException("Tidak dapat membuat file backup di Downloads.")
        var published = false

        try {
            val output = resolver.openOutputStream(uri, "w")
                ?: throw IllegalStateException("Tidak dapat menulis file backup di Downloads.")
            source.inputStream().use { input ->
                output.use { input.copyTo(it) }
            }

            val publishValues = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            if (resolver.update(uri, publishValues, null, null) != 1) {
                throw IllegalStateException("Tidak dapat menyelesaikan file backup.")
            }

            val renameValues = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, BACKUP_FILE_NAME)
            }
            if (resolver.update(uri, renameValues, null, null) != 1) {
                throw IllegalStateException("Tidak dapat mengganti nama file backup.")
            }
            published = true
            findBackupUris(resolver, BACKUP_FILE_NAME)
                .filter { it != uri }
                .forEach { resolver.delete(it, null, null) }
        } catch (error: Exception) {
            if (!published) resolver.delete(uri, null, null)
            throw error
        }
    }

    private fun copyBackupToCache(context: Context): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null
        val uri = findBackupUris(context.contentResolver, BACKUP_FILE_NAME).firstOrNull()
            ?: return null
        val destination = File(context.cacheDir, BACKUP_FILE_NAME)
        val input = context.contentResolver.openInputStream(uri)
            ?: throw IllegalStateException("Tidak dapat membaca file backup di Downloads.")
        input.use { source ->
            FileOutputStream(destination).use { source.copyTo(it) }
        }
        return destination.absolutePath
    }

    private fun findBackupUris(
        resolver: android.content.ContentResolver,
        fileName: String,
    ): List<Uri> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return emptyList()
        val projection = arrayOf(MediaStore.MediaColumns._ID)
        val selection =
            "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
        val args = arrayOf(fileName, BACKUP_DIRECTORY)
        val sortOrder = "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"
        val result = mutableListOf<Uri>()
        resolver.query(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            args,
            sortOrder,
        )?.use { cursor ->
            val idColumn = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
            while (cursor.moveToNext()) {
                result += ContentUris.withAppendedId(
                    MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                    cursor.getLong(idColumn),
                )
            }
        }
        return result
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        applicationContext = null
        executor.shutdown()
    }

    private companion object {
        const val BACKUP_FILE_NAME = "pos_app_auto_backup.posbackup"
        val BACKUP_DIRECTORY = "${Environment.DIRECTORY_DOWNLOADS}/POS App/"
    }
}
