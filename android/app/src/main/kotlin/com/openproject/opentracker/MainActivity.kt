package com.openproject.opentracker

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.view.WindowInsets
import android.view.WindowInsetsAnimationControlListener
import android.view.WindowInsetsAnimationController
import android.view.inputmethod.InputMethodManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.InstallException
import com.google.android.play.core.install.model.InstallErrorCode
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

// A FragmentActivity: local_auth's prompt (the app lock) needs one.
class MainActivity : FlutterFragmentActivity() {

    // Asks the Play Store, which does the network part: the app itself has no
    // INTERNET permission. "notPlay", "upToDate", "available" or "failed".
    private fun checkForUpdate(result: MethodChannel.Result) {
        val installer = try {
            if (Build.VERSION.SDK_INT >= 30) {
                packageManager.getInstallSourceInfo(packageName).installingPackageName
            } else {
                @Suppress("DEPRECATION")
                packageManager.getInstallerPackageName(packageName)
            }
        } catch (e: Exception) {
            null
        }
        if (installer != "com.android.vending") {
            result.success("notPlay")
            return
        }
        AppUpdateManagerFactory.create(this).appUpdateInfo
            .addOnSuccessListener { info ->
                result.success(
                    when (info.updateAvailability()) {
                        UpdateAvailability.UPDATE_AVAILABLE,
                        UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS -> "available"
                        UpdateAvailability.UPDATE_NOT_AVAILABLE -> "upToDate"
                        else -> "failed"
                    },
                )
            }
            .addOnFailureListener { e ->
                // Play no longer lists it for this account: nothing newer to get.
                val gone = e is InstallException &&
                    e.errorCode == InstallErrorCode.ERROR_APP_NOT_OWNED
                result.success(if (gone) "upToDate" else "failed")
            }
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        holdSplash()
    }

    // The Android 12+ splash, held when it would leave until the app has drawn
    // the very same picture under it (lib/app/branding_screen.dart), as
    // OpenFinances does: the system draws the splash icon at a size of its own
    // choosing, so the app asks where the mark's plate really is
    // ("splashPlate") and says when it's drawn there ("splashDone").
    private var splashView: android.view.View? = null
    private var splashPlate: Map<String, Int>? = null
    private var splashMeasured = false
    private var pendingPlate: MethodChannel.Result? = null

    private fun holdSplash() {
        if (Build.VERSION.SDK_INT < 31) return
        splashScreen.setOnExitAnimationListener { view ->
            splashView = view
            splashPlate = try { measurePlate(view) } catch (e: Exception) { null }
            splashMeasured = true
            pendingPlate?.success(splashPlate)
            pendingPlate = null
            // Never stuck: gone after 2 s whatever the app does.
            view.postDelayed({ removeSplash() }, 2000)
        }
    }

    private fun removeSplash() {
        if (Build.VERSION.SDK_INT < 31) return
        (splashView as? android.window.SplashScreenView)?.remove()
        splashView = null
    }

    /** The mark's plate on the splash (its color, #303237, brand.md), in
     *  pixels from the app's content view's top-left; null if not found. */
    private fun measurePlate(view: android.view.View): Map<String, Int>? {
        val w = view.width
        val h = view.height
        if (w <= 0 || h <= 0) return null
        val bmp = android.graphics.Bitmap.createBitmap(w, h, android.graphics.Bitmap.Config.ARGB_8888)
        view.draw(android.graphics.Canvas(bmp))
        val px = IntArray(w * h)
        bmp.getPixels(px, 0, w, 0, 0, w, h)
        bmp.recycle()
        // The plate's color, give or take. The flask's soft edges pass through
        // it too, but only the plate makes long unbroken runs of it: its
        // top and bottom rows and its side columns (the flask is inside).
        fun plate(c: Int) =
            Math.abs(((c shr 16) and 0xFF) - 0x30) <= 3 &&
                Math.abs(((c shr 8) and 0xFF) - 0x32) <= 3 &&
                Math.abs((c and 0xFF) - 0x37) <= 3
        val rowRun = IntArray(h)
        val colRun = IntArray(w)
        val colCur = IntArray(w)
        for (y in 0 until h) {
            var cur = 0
            val row = y * w
            for (x in 0 until w) {
                if (plate(px[row + x])) {
                    cur++
                    if (cur > rowRun[y]) rowRun[y] = cur
                    colCur[x]++
                    if (colCur[x] > colRun[x]) colRun[x] = colCur[x]
                } else {
                    cur = 0
                    colCur[x] = 0
                }
            }
        }
        val maxRow = rowRun.maxOrNull() ?: 0
        val maxCol = colRun.maxOrNull() ?: 0
        if (maxRow < 16 || maxCol < 16) return null
        val t = rowRun.indexOfFirst { it * 2 >= maxRow }
        val b = rowRun.indexOfLast { it * 2 >= maxRow }
        val l = colRun.indexOfFirst { it * 2 >= maxCol }
        val r = colRun.indexOfLast { it * 2 >= maxCol }
        if (t < 0 || l < 0 || r - l < 16) return null
        val at = IntArray(2)
        view.getLocationInWindow(at)
        val content = IntArray(2)
        findViewById<android.view.View>(android.R.id.content)?.getLocationInWindow(content)
        return mapOf(
            "l" to l + at[0] - content[0],
            "t" to t + at[1] - content[1],
            "w" to r - l + 1,
            "h" to b - t + 1,
        )
    }

    // Keyboard restore, as OpenFinances: Android hides the IME when our window
    // loses focus and, since FlutterView doesn't report itself as a text
    // editor, won't bring it back. We remember it was open and re-show it
    // ourselves, skipping the slide-in animation where the platform allows it
    // (API 30+; below it lib/shared/keyboard_restorer.dart does it).
    //
    // The flag stays set until the keyboard is actually seen open again: on
    // return from Recents the biometric prompt can grab focus right after we
    // re-show it, hiding it again: the next focus gain retries.
    private var imeRestorePending = false

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        val decor = window.decorView
        if (!hasFocus) {
            // Only ever SET here: a prompt appearing before the keyboard came
            // back must not wipe the pending restore.
            if (decor.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true) {
                imeRestorePending = true
            }
            return
        }
        if (!imeRestorePending) return
        // Post so the system has re-attached input to our window first.
        decor.post { showImeInstantly() }
        // Settle: if it's open (or we still have focus and it isn't coming,
        // e.g. no text field is focused any more), stop retrying. If focus
        // moved away again (biometric prompt), keep it pending.
        decor.postDelayed({
            if (!hasWindowFocus()) return@postDelayed
            imeRestorePending = false
        }, 600)
    }

    private fun showImeInstantly() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        val target = currentFocus ?: window.decorView
        val controller = target.windowInsetsController ?: return
        controller.controlWindowInsetsAnimation(
            WindowInsets.Type.ime(),
            0,
            null,
            null,
            object : WindowInsetsAnimationControlListener {
                override fun onReady(c: WindowInsetsAnimationController, types: Int) {
                    c.finish(true) // jump straight to "shown"
                }

                override fun onFinished(c: WindowInsetsAnimationController) {}

                override fun onCancelled(c: WindowInsetsAnimationController?) {
                    // Couldn't take control: fall back to a normal show.
                    val imm = getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager
                    imm.showSoftInput(target, 0)
                }
            }
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Settings > Data's backups, as OpenFinances saves them: straight into
        // Download (MediaStore, Android 10+: no permission) or a folder the
        // person picked with the system's folder picker (its access kept
        // across restarts). Android 9 and below would need a storage
        // permission for Download: there the app uses the system's save
        // screen instead ("canSaveDirect" false).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DOWNLOADS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canSaveDirect" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
                    "save" -> {
                        val fileName = call.argument<String>("fileName")
                        val mimeType = call.argument<String>("mimeType")
                        val bytes = call.argument<ByteArray>("bytes")
                        if (fileName == null || mimeType == null || bytes == null) {
                            result.error("BAD_ARGS", "Missing fileName/mimeType/bytes", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                            result.error("OLD_ANDROID", "Android 9 and below save through the system's screen", null)
                            return@setMethodCallHandler
                        }
                        try {
                            // Into the folder the person picked (the picker
                            // granted it), else Download.
                            val folder = call.argument<String>("folder")
                            val uri = if (folder != null) {
                                saveToFolder(Uri.parse(folder), fileName, mimeType, bytes)
                            } else {
                                saveToDownloads(fileName, mimeType, bytes)
                            }
                            result.success(uri.toString())
                        } catch (e: Exception) {
                            result.error("SAVE_FAILED", e.message, null)
                        }
                    }
                    "pickFolder" -> {
                        // {uri, name} of the folder picked; null: none.
                        if (pendingFolder != null) {
                            result.error("BUSY", "A folder is being picked", null)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                            )
                            // Opens where the current one is.
                            val current = call.argument<String>("current")
                            if (current != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                try {
                                    val tree = Uri.parse(current)
                                    putExtra(
                                        DocumentsContract.EXTRA_INITIAL_URI,
                                        DocumentsContract.buildDocumentUriUsingTree(
                                            tree, DocumentsContract.getTreeDocumentId(tree)
                                        )
                                    )
                                } catch (_: Exception) {}
                            }
                        }
                        pendingFolder = result
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_FOLDER)
                        } catch (e: Exception) {
                            pendingFolder = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                    "hasFolderAccess" -> {
                        // A folder restored from a backup comes without its access.
                        val uri = call.argument<String>("uri")
                        result.success(
                            contentResolver.persistedUriPermissions.any {
                                it.uri.toString() == uri && it.isWritePermission
                            }
                        )
                    }
                    "releaseFolder" -> {
                        // The folder is no longer used: its access goes.
                        val uri = call.argument<String>("uri")
                        if (uri != null) {
                            try {
                                contentResolver.releasePersistableUriPermission(
                                    Uri.parse(uri),
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                                )
                            } catch (_: Exception) {}
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "opentracker/app")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Where the splash's plate is (null: no splash to match);
                    // answered once the splash is about to leave.
                    "splashPlate" -> when {
                        Build.VERSION.SDK_INT < 31 -> result.success(null)
                        splashMeasured -> result.success(splashPlate)
                        else -> pendingPlate = result
                    }
                    "splashDone" -> {
                        removeSplash()
                        result.success(null)
                    }
                    // Settings > About: installed from Play? Is there a newer version?
                    "checkUpdate" -> checkForUpdate(result)
                    // Settings > About: the installed version, as OpenFinances asks it.
                    "version" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode
                        else @Suppress("DEPRECATION") info.versionCode.toLong()
                        result.success("${info.versionName}+$code") // e.g. 1.0.0+1
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private val DOWNLOADS = "opentracker/downloads"
    private val REQ_FOLDER = 1006
    private var pendingFolder: MethodChannel.Result? = null

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_FOLDER) return
        val res = pendingFolder ?: return
        pendingFolder = null
        val tree = data?.data
        if (resultCode != RESULT_OK || tree == null) {
            res.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                tree,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            res.success(mapOf("uri" to tree.toString(), "name" to folderName(tree)))
        } catch (e: Exception) {
            res.error("NO_ACCESS", e.message, null)
        }
    }

    /** A picked folder's name, as the Files app shows it. */
    private fun folderName(tree: Uri): String {
        val id = DocumentsContract.getTreeDocumentId(tree)
        try {
            val doc = DocumentsContract.buildDocumentUriUsingTree(tree, id)
            contentResolver.query(
                doc, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null
            )?.use { c ->
                if (c.moveToFirst()) c.getString(0)?.let { if (it.isNotBlank()) return it }
            }
        } catch (_: Exception) {}
        return id.substringAfterLast('/').substringAfter(':').ifBlank { id }
    }

    @Throws(IOException::class)
    private fun saveToFolder(tree: Uri, fileName: String, mimeType: String, bytes: ByteArray): Uri {
        val parent = DocumentsContract.buildDocumentUriUsingTree(
            tree, DocumentsContract.getTreeDocumentId(tree)
        )
        val doc = DocumentsContract.createDocument(contentResolver, parent, mimeType, fileName)
            ?: throw IOException("Failed to create the file")
        contentResolver.openOutputStream(doc)?.use { out ->
            out.write(bytes)
            out.flush()
        } ?: throw IOException("Failed to open output stream")
        return doc
    }

    /** Android 10+ (scoped storage): MediaStore's Download, no permission. */
    @Throws(IOException::class)
    private fun saveToDownloads(fileName: String, mimeType: String, bytes: ByteArray): Uri {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) throw IOException("Android 10 or later only")
        val resolver = applicationContext.contentResolver
        val collection = MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, fileName)
            put(MediaStore.Downloads.MIME_TYPE, mimeType)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val item = resolver.insert(collection, values)
            ?: throw IOException("Failed to create MediaStore entry")
        resolver.openOutputStream(item)?.use { out ->
            out.write(bytes)
            out.flush()
        } ?: throw IOException("Failed to open output stream")
        val publish = ContentValues().apply {
            put(MediaStore.Downloads.IS_PENDING, 0)
        }
        resolver.update(item, publish, null, null)
        return item
    }
}
