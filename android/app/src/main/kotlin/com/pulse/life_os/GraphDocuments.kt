package com.pulse.life_os

import android.app.Activity
import android.content.Intent
import android.content.res.Configuration
import android.content.res.Resources
import android.net.Uri
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import java.io.File
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.InputStreamReader
import java.util.Locale
import java.util.UUID

internal class GraphDocuments(private val activity: Activity, messenger: BinaryMessenger) {
    private val resolver = activity.contentResolver
    private val picker = MethodChannel(messenger, "pulse/graph_folder_picker")
    private val files = MethodChannel(
        messenger, "pulse/graph_files", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue(),
    )
    private data class FolderPick(val result: MethodChannel.Result, val resources: Resources)
    private var pendingPick: FolderPick? = null
    private data class Export(
        val name: String,
        val bytes: ByteArray?,
        val archive: File?,
        val result: MethodChannel.Result,
        val resources: Resources,
    )
    private var pendingExport: Export? = null
    private var pendingImport: MethodChannel.Result? = null

    private fun resourcesFor(call: MethodCall): Resources {
        val languageCode = call.argument<String>("languageCode")
        if (languageCode != "ru" && languageCode != "en") return activity.resources
        val configuration = Configuration(activity.resources.configuration).apply {
            setLocale(Locale.forLanguageTag(languageCode))
        }
        return activity.createConfigurationContext(configuration).resources
    }

    private fun messageFor(resources: Resources, error: Exception, fallback: Int): String =
        if (error is DocumentFailure) {
            resources.getString(error.messageId, *error.arguments)
        } else {
            resources.getString(fallback)
        }

    init {
        picker.setMethodCallHandler { call, result ->
            val resources = resourcesFor(call)
            when {
                call.method == "openArchive" -> {
                    if (pendingImport != null) {
                        result.error("busy", "An import is already in progress", null)
                    } else {
                        pendingImport = result
                        try {
                            activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                            }, importRequestCode)
                        } catch (error: Exception) {
                            pendingImport = null
                            result.error("archive_picker", error.message, null)
                        }
                    }
                }
                call.method == "saveExport" -> chooseExportDestination(call, result, resources)
                call.method != "pickFolder" -> result.notImplemented()
                pendingPick != null -> result.error("busy", resources.getString(R.string.graph_folder_picker_busy), null)
                else -> {
                    pendingPick = FolderPick(result, resources)
                    try {
                        activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(grantFlags or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                        }, requestCode)
                    } catch (error: Exception) {
                        pendingPick = null
                        result.error("folder_picker", messageFor(resources, error, R.string.graph_folder_picker_failed), null)
                    }
                }
            }
        }
        files.setMethodCallHandler { call, result ->
            try {
                if (call.method == "open" || call.method == "openLocal") {
                    val uri = Uri.parse(operate(call) as String)
                    val name = call.argument<String>("path") ?: call.argument<List<String>>("parts")?.lastOrNull().orEmpty()
                    val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase())
                        ?: resolver.getType(uri) ?: "application/octet-stream"
                    activity.runOnUiThread {
                        try {
                            activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, mime)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            })
                            result.success(true)
                        } catch (_: android.content.ActivityNotFoundException) {
                            result.success(false)
                        } catch (error: Exception) {
                            result.error("open_file", error.message, null)
                        }
                    }
                    return@setMethodCallHandler
                }
                result.success(operate(call))
            } catch (error: SecurityException) {
                result.error("folder_access", resourcesFor(call).getString(R.string.graph_folder_permission_lost), null)
            } catch (error: Exception) {
                result.error("folder_operation", messageFor(resourcesFor(call), error, R.string.graph_folder_operation_failed), null)
            }
        }
    }

    private fun chooseExportDestination(call: MethodCall, result: MethodChannel.Result, resources: Resources) {
        if (pendingExport != null) {
            result.error("busy", resources.getString(R.string.graph_export_picker_busy), null)
            return
        }
        try {
            val name = requireNotNull(call.argument<String>("name"))
            if (!validName(name)) throw DocumentFailure(R.string.graph_export_invalid_name)
            val archive = call.argument<String>("archive")?.let {
                val file = File(it).canonicalFile
                require(file.parentFile?.parentFile == activity.cacheDir.canonicalFile &&
                    file.parentFile?.name?.startsWith("pulse-export-") == true &&
                    file.name == "Pulse.zip" && file.isFile)
                file
            }
            val bytes = if (archive == null) requireNotNull(call.argument<ByteArray>("bytes")) else null
            val mime = requireNotNull(call.argument<String>("mime"))
            pendingExport = Export(name, bytes, archive, result, resources)
            activity.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = mime
                putExtra(Intent.EXTRA_TITLE, name)
            }, exportRequestCode)
        } catch (error: Exception) {
            pendingExport = null
            result.error("export_picker", messageFor(resources, error, R.string.graph_export_picker_failed), null)
        }
    }

    fun onActivityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request == importRequestCode) {
            val reply = pendingImport ?: return true
            pendingImport = null
            val uri = data?.data
            if (code != Activity.RESULT_OK || uri == null) {
                reply.success(null)
                return true
            }
            Thread {
                val target = File(activity.cacheDir, "pulse-import-${UUID.randomUUID()}.zip")
                try {
                    require(uri.scheme == "content")
                    requireNotNull(resolver.openInputStream(uri)).use { source ->
                        target.outputStream().use { source.copyTo(it) }
                    }
                    reply.success(target.path)
                } catch (error: Exception) {
                    target.delete()
                    reply.error("archive_read", error.message, null)
                }
            }.start()
            return true
        }
        if (request == exportRequestCode) {
            val export = pendingExport ?: return true
            pendingExport = null
            val uri = data?.data
            if (code != Activity.RESULT_OK || uri == null) {
                export.result.success(null)
                return true
            }
            Thread {
                try {
                    val output = resolver.openOutputStream(uri, "wt")
                        ?: throw DocumentFailure(R.string.graph_export_open_failed)
                    output.use { sink ->
                        if (export.archive != null) {
                            export.archive.inputStream().use { source -> source.copyTo(sink) }
                        } else {
                            sink.write(requireNotNull(export.bytes))
                        }
                    }
                    export.result.success(export.name)
                } catch (error: Exception) {
                    export.result.error("export_write", messageFor(export.resources, error, R.string.graph_export_write_failed), null)
                }
            }.start()
            return true
        }
        if (request != requestCode) return false
        val (result, resources) = pendingPick ?: return true
        pendingPick = null
        val tree = data?.data
        if (code != Activity.RESULT_OK || tree == null) {
            result.success(null)
            return true
        }
        try {
            val flags = data.flags and grantFlags
            if (flags != grantFlags || !DocumentsContract.isTreeUri(tree)) {
                throw DocumentFailure(R.string.graph_folder_permission_required)
            }
            resolver.takePersistableUriPermission(tree, flags)
            val id = DocumentsContract.getTreeDocumentId(tree)
            val name = id.substringAfterLast('/').substringAfterLast(':')
            result.success(mapOf("uri" to tree.toString(), "name" to name.ifEmpty { resources.getString(R.string.graph_picked_folder) }))
        } catch (error: Exception) {
            result.error("folder_access", messageFor(resources, error, R.string.graph_folder_permission_lost), null)
        }
        return true
    }

    fun dispose() {
        pendingImport?.success(null)
        pendingImport = null
        pendingPick?.result?.success(null)
        pendingPick = null
        pendingExport?.result?.success(null)
        pendingExport = null
        picker.setMethodCallHandler(null)
        files.setMethodCallHandler(null)
    }

    private data class Entry(val uri: Uri, val name: String, val mime: String, val modifiedAt: Long) {
        val type get() = if (mime == Document.MIME_TYPE_DIR) "directory" else "file"
    }

    private open class DocumentFailure(
        val messageId: Int,
        vararg val arguments: String,
        cause: Throwable? = null,
    ) : IOException(cause)

    private class NameCollision(name: String) : DocumentFailure(R.string.graph_file_exists, name)

    private fun readPrefix(input: InputStream, limit: Int): ByteArray {
        require(limit >= 0)
        val result = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (result.size() < limit) {
            val count = input.read(buffer, 0, minOf(buffer.size, limit - result.size()))
            if (count <= 0) break
            result.write(buffer, 0, count)
        }
        return result.toByteArray()
    }

    private fun operate(call: MethodCall): Any? {
        if (call.method == "openLocal") {
            val source = File(requireNotNull(call.argument<String>("path"))).canonicalFile
            require(source.isFile) { "Resource file is unavailable" }
            val documents = File(activity.applicationInfo.dataDir, "app_flutter").canonicalFile
            val target = if (source.path.startsWith(documents.path + File.separator)) source else {
                val cache = File(activity.cacheDir, "resource_open").apply { mkdirs() }
                File(cache, source.name).also {
                    if (it.canonicalFile != source) source.copyTo(it, overwrite = true)
                }
            }
            return FileProvider.getUriForFile(activity, "${activity.packageName}.resource_files", target).toString()
        }
        val tree = Uri.parse(requireNotNull(call.argument<String>("tree")))
        if (!resolver.persistedUriPermissions.any { it.uri == tree && it.isReadPermission && it.isWritePermission }) {
            throw SecurityException("Folder permission was revoked")
        }
        val parts = requireNotNull(call.argument<List<String>>("parts"))
        if (!parts.all(::validName)) throw DocumentFailure(R.string.graph_invalid_relative_path)
        val root = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        return when (call.method) {
            "open" -> requireEntry(root, parts).let {
                require(it.type == "file") { "Resource is not a file" }
                it.uri.toString()
            }
            "type" -> resolve(root, parts)?.type ?: "missing"
            "list" -> children(requireEntry(root, parts).uri).map {
                mapOf("name" to it.name, "type" to it.type, "modifiedAt" to it.modifiedAt)
            }
            "read" -> resolve(root, parts)?.let(::read)
            "copyForArchive" -> {
                val local = File(requireNotNull(call.argument<String>("destination"))).canonicalFile
                require(local.parentFile?.parentFile == activity.cacheDir.canonicalFile &&
                    local.parentFile?.name?.startsWith("pulse-export-") == true && local.createNewFile())
                requireNotNull(resolver.openInputStream(requireEntry(root, parts).uri)).use { input ->
                    local.outputStream().use { output -> input.copyTo(output) }
                }
                null
            }
            "readBytes" -> {
                val entry = requireEntry(root, parts)
                val limit = call.argument<Int>("limit")
                resolver.openInputStream(entry.uri)?.use { input ->
                    if (limit == null) input.readBytes() else readPrefix(input, limit)
                } ?: throw DocumentFailure(R.string.graph_read_failed, entry.name)
            }
            "writeNewBytes" -> {
                val parent = requireEntry(root, parts.dropLast(1)).uri
                val name = parts.last()
                if (child(parent, name) != null) throw NameCollision(name)
                val bytes = requireNotNull(call.argument<ByteArray>("bytes"))
                var owned = DocumentsContract.createDocument(resolver, parent, "application/octet-stream", ".pulse-${UUID.randomUUID()}.tmp")
                    ?: throw DocumentFailure(R.string.graph_temp_file_failed, name)
                try {
                    val descriptor = resolver.openFileDescriptor(owned, "rw")
                        ?: throw DocumentFailure(R.string.graph_open_for_write_failed)
                    ParcelFileDescriptor.AutoCloseOutputStream(descriptor).use { output ->
                        output.write(bytes)
                        output.fd.sync()
                    }
                    if (child(parent, name) != null) throw NameCollision(name)
                    owned = DocumentsContract.renameDocument(resolver, owned, name)
                        ?: throw DocumentFailure(R.string.graph_save_failed, name)
                    val saved = child(parent, name)
                    if (saved != null && saved.uri != owned) throw NameCollision(name)
                    if (saved == null) throw DocumentFailure(R.string.graph_file_name_changed, name)
                } catch (error: Exception) {
                    runCatching { DocumentsContract.deleteDocument(resolver, owned) }
                    throw error
                }
                null
            }
            "createDirectory" -> {
                createDirectories(root, parts)
                null
            }
            "writeNew" -> {
                val parent = requireEntry(root, parts.dropLast(1)).uri
                writeNew(parent, parts.last(), requireNotNull(call.argument<String>("content")))
                null
            }
            "replace" -> replace(
                requireEntry(root, parts.dropLast(1)).uri,
                parts.last(),
                requireNotNull(call.argument<String>("content")),
                call.argument<String>("expected"),
            )
            "delete" -> {
                val entry = requireEntry(root, parts)
                if (entry.type != "file" || !DocumentsContract.deleteDocument(resolver, entry.uri)) {
                    throw DocumentFailure(R.string.graph_delete_failed, entry.name)
                }
                null
            }
            else -> throw DocumentFailure(R.string.graph_unknown_operation)
        }
    }

    private fun validName(name: String): Boolean =
        name.isNotEmpty() && name != "." && name != ".." && '/' !in name && '\\' !in name && '\u0000' !in name

    private fun children(parent: Uri): List<Entry> {
        val query = DocumentsContract.buildChildDocumentsUriUsingTree(parent, DocumentsContract.getDocumentId(parent))
        return resolver.query(query, columns, null, null, null)?.use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    val name = cursor.getString(1)
                    if (validName(name)) add(Entry(
                        DocumentsContract.buildDocumentUriUsingTree(parent, cursor.getString(0)),
                        name, cursor.getString(2), cursor.getLong(3),
                    ))
                }
            }
        } ?: throw DocumentFailure(R.string.graph_open_folder_failed)
    }

    private fun child(parent: Uri, name: String): Entry? {
        val matches = children(parent).filter { it.name == name }
        if (matches.size > 1) throw DocumentFailure(R.string.graph_duplicate_name, name)
        return matches.singleOrNull()
    }

    private fun resolve(root: Uri, parts: List<String>): Entry? {
        var entry = resolver.query(root, columns, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) Entry(root, cursor.getString(1), cursor.getString(2), cursor.getLong(3)) else null
        } ?: throw DocumentFailure(R.string.graph_folder_unavailable)
        for (part in parts) {
            if (entry.type != "directory") throw DocumentFailure(R.string.graph_expected_folder, entry.name)
            entry = child(entry.uri, part) ?: return null
        }
        return entry
    }

    private fun requireEntry(root: Uri, parts: List<String>): Entry =
        resolve(root, parts) ?: throw DocumentFailure(R.string.graph_entry_unavailable, parts.lastOrNull().orEmpty())

    private fun createDirectories(root: Uri, parts: List<String>) {
        var parent = requireEntry(root, emptyList()).uri
        for (part in parts) {
            val entry = child(parent, part)
            parent = if (entry == null) {
                val created = DocumentsContract.createDocument(resolver, parent, Document.MIME_TYPE_DIR, part)
                    ?: throw DocumentFailure(R.string.graph_create_folder_failed, part)
                val result = child(parent, part)
                if (result?.uri != created) {
                    runCatching { DocumentsContract.deleteDocument(resolver, created) }
                    throw DocumentFailure(R.string.graph_folder_name_changed, part)
                }
                created
            } else {
                if (entry.type != "directory") throw DocumentFailure(R.string.graph_expected_folder, part)
                entry.uri
            }
        }
    }

    private fun read(entry: Entry): String {
        if (entry.type != "file") throw DocumentFailure(R.string.graph_expected_file, entry.name)
        return resolver.openInputStream(entry.uri)?.use { input ->
            InputStreamReader(input, Charsets.UTF_8.newDecoder()).buffered().readText()
        }
            ?: throw DocumentFailure(R.string.graph_read_failed, entry.name)
    }

    private fun write(uri: Uri, content: String) {
        val descriptor = resolver.openFileDescriptor(uri, "rw") ?: throw DocumentFailure(R.string.graph_open_for_write_failed)
        ParcelFileDescriptor.AutoCloseOutputStream(descriptor).use { output ->
            output.write(content.toByteArray(Charsets.UTF_8))
            output.channel.truncate(output.channel.position())
            output.fd.sync()
        }
    }

    private fun writeNew(parent: Uri, name: String, content: String) {
        if (child(parent, name) != null) throw NameCollision(name)
        val temporary = DocumentsContract.createDocument(resolver, parent, "application/octet-stream", ".pulse-${UUID.randomUUID()}.tmp")
            ?: throw DocumentFailure(R.string.graph_temp_file_failed, name)
        var owned = temporary
        try {
            write(temporary, content)
            if (child(parent, name) != null) throw NameCollision(name)
            owned = DocumentsContract.renameDocument(resolver, temporary, name)
                ?: throw DocumentFailure(R.string.graph_save_failed, name)
            val saved = child(parent, name)
            if (saved != null && saved.uri != owned) throw NameCollision(name)
            if (saved == null) throw DocumentFailure(R.string.graph_file_name_changed, name)
        } catch (error: Exception) {
            runCatching { DocumentsContract.deleteDocument(resolver, owned) }
            throw error
        }
    }

    private fun replace(parent: Uri, name: String, content: String, expected: String?): Boolean {
        val original = child(parent, name)
        if (original?.let(::read) != expected) return false
        if (original == null) {
            return try {
                writeNew(parent, name, content)
                true
            } catch (_: NameCollision) {
                false
            }
        }
        if (content == expected) return true
        // The document provider does not expose an atomic overwrite. Keep the
        // previous revision until its replacement has been flushed to disk.
        val recoveryName = ".pulse-previous-${UUID.randomUUID()}-$name"
        writeNew(parent, recoveryName, expected!!)
        val recovery = requireNotNull(child(parent, recoveryName))
        val current = child(parent, name)
        if (current?.uri != original.uri || read(current) != expected) {
            runCatching { DocumentsContract.deleteDocument(resolver, recovery.uri) }
            return false
        }
        try {
            write(current.uri, content)
        } catch (error: Exception) {
            throw DocumentFailure(R.string.graph_write_interrupted, name, recoveryName, cause = error)
        }
        runCatching { DocumentsContract.deleteDocument(resolver, recovery.uri) }
        return true
    }

    private companion object {
        const val requestCode = 4839
        const val exportRequestCode = 4840
        const val importRequestCode = 4841
        const val grantFlags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        val columns = arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE, Document.COLUMN_LAST_MODIFIED)
    }
}
