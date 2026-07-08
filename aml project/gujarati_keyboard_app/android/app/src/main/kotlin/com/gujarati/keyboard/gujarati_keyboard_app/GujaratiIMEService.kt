package com.gujarati.keyboard.gujarati_keyboard_app

import android.content.ClipboardManager
import android.content.ClipData
import android.content.ClipDescription
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.inputmethodservice.InputMethodService
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.widget.FrameLayout
import android.widget.TextView
import androidx.core.content.FileProvider
import androidx.core.view.inputmethod.InputConnectionCompat
import androidx.core.view.inputmethod.InputContentInfoCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.android.FlutterTextureView
import java.io.File
import java.io.FileOutputStream
import java.net.URL

/**
 * Android InputMethodService that renders the Gujarati keyboard
 * using a dedicated Flutter engine. This makes the keyboard
 * appear in Settings → Languages & input → Manage keyboards
 * as "ગુજરાતી કીબોર્ડ".
 */
class GujaratiIMEService : InputMethodService() {

    private var flutterEngine: FlutterEngine? = null
    private var methodChannel: MethodChannel? = null
    private var flutterView: FlutterView? = null
    private var keyboardContainer: View? = null
    private var loadingOverlay: TextView? = null
    private var requestedKeyboardHeightPx: Int = 0
    private var modalTouchBlockingEnabled: Boolean = false
    private var clipboardManager: ClipboardManager? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private val clipboardListener = ClipboardManager.OnPrimaryClipChangedListener {
        dispatchClipboardText()
    }

    private val flutterUiDisplayListener = object : FlutterUiDisplayListener {
        override fun onFlutterUiDisplayed() {
            android.util.Log.d("GujaratiIME", "Flutter first frame displayed")
            mainHandler.post {
                loadingOverlay?.visibility = View.GONE
            }
        }

        override fun onFlutterUiNoLongerDisplayed() {
            android.util.Log.d("GujaratiIME", "Flutter UI no longer displayed")
            mainHandler.post {
                loadingOverlay?.visibility = View.VISIBLE
            }
        }
    }

    companion object {
        private const val CHANNEL = "com.gujarati.keyboard/ime"
        // Must mirror lib/keyboard/keyboard_metrics.dart
        // KeyboardMetrics.imeDefaultPortraitDp / imeDefaultLandscapeDp
        private const val KEYBOARD_HEIGHT_DP_PORTRAIT = 430
        private const val KEYBOARD_HEIGHT_DP_LANDSCAPE = 260
    }

    private fun resolveKeyboardHeightDp(): Int {
        return if (resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE) {
            KEYBOARD_HEIGHT_DP_LANDSCAPE
        } else {
            KEYBOARD_HEIGHT_DP_PORTRAIT
        }
    }

    private fun dpToPx(dp: Int): Int {
        return (dp * resources.displayMetrics.density).toInt()
    }

    private fun pxToDp(px: Int): Int {
        return (px / resources.displayMetrics.density).toInt()
    }

    private fun clampRequestedKeyboardHeightPx(heightPx: Int): Int {
        val metrics = resources.displayMetrics
        val viewportHeight = metrics.heightPixels
        val isLandscape =
            resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val maxHeight = if (isLandscape) {
            // Must mirror KeyboardMetrics.imeLandscapeNativeMaxRatio
            (viewportHeight * 0.62f).toInt()
        } else {
            // Must mirror KeyboardMetrics.imePortraitNativeMaxRatio
            (viewportHeight * 0.68f).toInt()
        }
        // Must mirror KeyboardMetrics.imeLandscapeNativeMinDp / imePortraitNativeMinDp
        val minHeight = dpToPx(if (isLandscape) 150 else 240)
        return heightPx.coerceIn(minHeight, maxHeight)
    }

    private fun notifyFlutterPanelHeight(heightDp: Int) {
        try {
            methodChannel?.invokeMethod(
                "setImePanelHeightDp",
                mapOf("heightDp" to heightDp)
            )
        } catch (e: Exception) {
            android.util.Log.w("GujaratiIME", "Failed to sync IME panel height", e)
        }
    }

    override fun onCreate() {
        super.onCreate()
        android.util.Log.d("GujaratiIME", "onCreate called")
        clipboardManager = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        clipboardManager?.addPrimaryClipChangedListener(clipboardListener)
        
        // Initialize Flutter engine early
        initializeFlutterEngine()
    }

    private fun readClipboardText(): String {
        val cm = clipboardManager ?: return ""
        return try {
            val clip = cm.primaryClip
            if (clip != null && clip.itemCount > 0) {
                clip.getItemAt(0).coerceToText(applicationContext).toString().trim()
            } else {
                ""
            }
        } catch (_: Exception) {
            ""
        }
    }

    private fun dispatchClipboardText() {
        val text = readClipboardText()
        mainHandler.post {
            try {
                methodChannel?.invokeMethod("clipboardChanged", text)
            } catch (_: Exception) {}
        }
    }

    private fun setClipboardText(text: String) {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return
        try {
            val cm = clipboardManager ?: return
            cm.setPrimaryClip(ClipData.newPlainText("GujaratiKeyboard", trimmed))
            dispatchClipboardText()
        } catch (_: Exception) {}
    }

    private fun insertRichContentAsync(
        mediaUrl: String,
        mimeType: String,
        fallbackText: String,
        result: MethodChannel.Result
    ) {
        Thread {
            try {
                val safeExtension = when {
                    mimeType.contains("gif") -> "gif"
                    mimeType.contains("webp") -> "webp"
                    mimeType.contains("png") -> "png"
                    else -> "bin"
                }

                val contentDir = File(cacheDir, "ime_shared").apply { mkdirs() }
                val outFile = File(contentDir, "tenor_${System.currentTimeMillis()}.$safeExtension")
                val connection = URL(mediaUrl).openConnection().apply {
                    connectTimeout = 10000
                    readTimeout = 15000
                }

                connection.getInputStream().use { input ->
                    FileOutputStream(outFile).use { output ->
                        input.copyTo(output)
                    }
                }

                mainHandler.post {
                    try {
                        val inputConnection = currentInputConnection
                        val editorInfo = currentInputEditorInfo
                        if (inputConnection == null || editorInfo == null) {
                            if (fallbackText.isNotEmpty()) {
                                currentInputConnection?.commitText(fallbackText, 1)
                            }
                            result.success(false)
                            return@post
                        }

                        val contentUri: Uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            outFile
                        )

                        val targetPackage = editorInfo.packageName
                        if (!targetPackage.isNullOrEmpty()) {
                            grantUriPermission(
                                targetPackage,
                                contentUri,
                                Intent.FLAG_GRANT_READ_URI_PERMISSION
                            )
                        }

                        val description = ClipDescription(outFile.name, arrayOf(mimeType))
                        val contentInfo = InputContentInfoCompat(contentUri, description, null)
                        val committed = InputConnectionCompat.commitContent(
                            inputConnection,
                            editorInfo,
                            contentInfo,
                            InputConnectionCompat.INPUT_CONTENT_GRANT_READ_URI_PERMISSION,
                            null
                        )

                        if (!committed && fallbackText.isNotEmpty()) {
                            inputConnection.commitText(fallbackText, 1)
                        }
                        result.success(committed)
                    } catch (e: Exception) {
                        android.util.Log.e("GujaratiIME", "Rich content commit failed", e)
                        if (fallbackText.isNotEmpty()) {
                            currentInputConnection?.commitText(fallbackText, 1)
                        }
                        result.success(false)
                    }
                }
            } catch (e: Exception) {
                android.util.Log.e("GujaratiIME", "Rich content download failed", e)
                mainHandler.post {
                    if (fallbackText.isNotEmpty()) {
                        currentInputConnection?.commitText(fallbackText, 1)
                    }
                    result.success(false)
                }
            }
        }.start()
    }

    private fun initializeFlutterEngine() {
        try {
            flutterEngine = FlutterEngine(this).also { engine ->
                android.util.Log.d("GujaratiIME", "FlutterEngine created")

                engine.renderer.addIsDisplayingFlutterUiListener(flutterUiDisplayListener)
                android.util.Log.d("GujaratiIME", "Flutter UI display listener attached")
                
                // CRITICAL: Automatically register plugins!
                GeneratedPluginRegistrant.registerWith(engine)
                android.util.Log.d("GujaratiIME", "Plugins registered")

                val loader = FlutterInjector.instance().flutterLoader()
                if (!loader.initialized()) {
                    loader.startInitialization(applicationContext)
                }
                loader.ensureInitializationComplete(applicationContext, null)
                android.util.Log.d("GujaratiIME", "Flutter loader initialized")

                // Execute Dart entrypoint - this starts the Flutter app
                engine.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(
                        loader.findAppBundlePath(),
                        "imeMain"
                    )
                )
                android.util.Log.d("GujaratiIME", "Dart entry point executed for imeMain")

                // Set up method channel for communication
                methodChannel = MethodChannel(
                    engine.dartExecutor.binaryMessenger,
                    CHANNEL
                ).also { ch ->
                    ch.setMethodCallHandler { call, result ->
                        when (call.method) {
                            "setRequestedHeight" -> {
                                val heightDp = call.argument<Double>("heightDp")
                                if (heightDp != null) {
                                    requestedKeyboardHeightPx =
                                        clampRequestedKeyboardHeightPx(dpToPx(heightDp.toInt()))
                                    // Echo the actual clamped height back to Dart so Flutter
                                    // knows exactly how much space was allocated.
                                    val actualDp = pxToDp(requestedKeyboardHeightPx)
                                    mainHandler.post {
                                        notifyFlutterPanelHeight(actualDp)
                                        keyboardContainer?.requestLayout()
                                        window?.window?.decorView?.requestLayout()
                                    }
                                }
                                result.success(null)
                            }
                            "insertText" -> {
                                val text = call.argument<String>("text") ?: ""
                                when (text) {
                                    "\n" -> {
                                        currentInputConnection?.sendKeyEvent(
                                            android.view.KeyEvent(
                                                android.view.KeyEvent.ACTION_DOWN,
                                                android.view.KeyEvent.KEYCODE_ENTER
                                            )
                                        )
                                        currentInputConnection?.sendKeyEvent(
                                            android.view.KeyEvent(
                                                android.view.KeyEvent.ACTION_UP,
                                                android.view.KeyEvent.KEYCODE_ENTER
                                            )
                                        )
                                    }
                                    else -> currentInputConnection?.commitText(text, 1)
                                }
                                result.success(null)
                            }
                            "deleteBackward" -> {
                                currentInputConnection?.deleteSurroundingText(1, 0)
                                result.success(null)
                            }
                            "deleteForward" -> {
                                currentInputConnection?.deleteSurroundingText(0, 1)
                                result.success(null)
                            }
                            "sendAction" -> {
                                val action = call.argument<Int>("action")
                                    ?: EditorInfo.IME_ACTION_DONE
                                currentInputConnection?.performEditorAction(action)
                                result.success(null)
                            }
                            "getClipboard" -> {
                                try {
                                    result.success(readClipboardText())
                                } catch (e: Exception) {
                                    result.success("")
                                }
                            }
                            "insertRichContent" -> {
                                val mediaUrl = call.argument<String>("mediaUrl") ?: ""
                                val mimeType = call.argument<String>("mimeType") ?: "image/gif"
                                val fallbackText = call.argument<String>("fallbackText") ?: ""
                                if (mediaUrl.isBlank()) {
                                    result.success(false)
                                } else {
                                    insertRichContentAsync(mediaUrl, mimeType, fallbackText, result)
                                }
                            }
                            "selectAll" -> {
                                currentInputConnection?.performContextMenuAction(android.R.id.selectAll)
                                result.success(null)
                            }
                            "copySelected" -> {
                                val selected = currentInputConnection?.getSelectedText(0)?.toString()?.trim().orEmpty()
                                if (selected.isNotEmpty()) {
                                    setClipboardText(selected)
                                } else {
                                    currentInputConnection?.performContextMenuAction(android.R.id.copy)
                                    dispatchClipboardText()
                                }
                                result.success(null)
                            }
                            "cutSelected" -> {
                                val selected = currentInputConnection?.getSelectedText(0)?.toString()?.trim().orEmpty()
                                if (selected.isNotEmpty()) {
                                    setClipboardText(selected)
                                }
                                currentInputConnection?.performContextMenuAction(android.R.id.cut)
                                dispatchClipboardText()
                                result.success(null)
                            }
                            "moveCursorLeft" -> {
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_DOWN,
                                        android.view.KeyEvent.KEYCODE_DPAD_LEFT
                                    )
                                )
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_UP,
                                        android.view.KeyEvent.KEYCODE_DPAD_LEFT
                                    )
                                )
                                result.success(null)
                            }
                            "moveCursorRight" -> {
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_DOWN,
                                        android.view.KeyEvent.KEYCODE_DPAD_RIGHT
                                    )
                                )
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_UP,
                                        android.view.KeyEvent.KEYCODE_DPAD_RIGHT
                                    )
                                )
                                result.success(null)
                            }
                            "moveCursorUp" -> {
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_DOWN,
                                        android.view.KeyEvent.KEYCODE_DPAD_UP
                                    )
                                )
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_UP,
                                        android.view.KeyEvent.KEYCODE_DPAD_UP
                                    )
                                )
                                result.success(null)
                            }
                            "moveCursorDown" -> {
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_DOWN,
                                        android.view.KeyEvent.KEYCODE_DPAD_DOWN
                                    )
                                )
                                currentInputConnection?.sendKeyEvent(
                                    android.view.KeyEvent(
                                        android.view.KeyEvent.ACTION_UP,
                                        android.view.KeyEvent.KEYCODE_DPAD_DOWN
                                    )
                                )
                                result.success(null)
                            }
                            "moveCursorByDelta" -> {
                                val delta = call.argument<Int>("delta") ?: 0
                                val keyCode = if (delta > 0)
                                    android.view.KeyEvent.KEYCODE_DPAD_RIGHT
                                else
                                    android.view.KeyEvent.KEYCODE_DPAD_LEFT
                                val steps = kotlin.math.abs(delta)
                                for (i in 0 until steps) {
                                    currentInputConnection?.sendKeyEvent(
                                        android.view.KeyEvent(
                                            android.view.KeyEvent.ACTION_DOWN, keyCode
                                        )
                                    )
                                    currentInputConnection?.sendKeyEvent(
                                        android.view.KeyEvent(
                                            android.view.KeyEvent.ACTION_UP, keyCode
                                        )
                                    )
                                }
                                result.success(null)
                            }
                            "setModalTouchBlocking" -> {
                                modalTouchBlockingEnabled = call.argument<Boolean>("enabled") == true
                                mainHandler.post {
                                    window?.window?.decorView?.requestLayout()
                                }
                                result.success(null)
                            }
                            "hideKeyboard" -> {
                                requestHideSelf(0)
                                result.success(null)
                            }
                            else -> result.notImplemented()
                        }
                    }
                    android.util.Log.d("GujaratiIME", "Method channel initialized")
                }
            }
        } catch (e: Exception) {
            android.util.Log.e("GujaratiIME", "Failed to create FlutterEngine", e)
        }
    }

    override fun onCreateExtractTextView(): View? {
        // Disable the full-screen extract UI so we always show only the keyboard.
        return null
    }

    override fun onCreateInputView(): View? {
        android.util.Log.d("GujaratiIME", "onCreateInputView called")
        
        val engine = flutterEngine ?: run {
            android.util.Log.e("GujaratiIME", "FlutterEngine not initialized in onCreateInputView")
            return null
        }

        val keyboardHeightDp = resolveKeyboardHeightDp()
        val keyboardHeightPx = clampRequestedKeyboardHeightPx(dpToPx(keyboardHeightDp))
        val actualKeyboardHeightDp = pxToDp(keyboardHeightPx)
        requestedKeyboardHeightPx = keyboardHeightPx
        android.util.Log.d("GujaratiIME", "Keyboard height: $keyboardHeightPx px ($actualKeyboardHeightDp dp)")

        // Create full-height container. Insets + touchableRegion will expose
        // only the keyboard panel area and leave the top area pass-through.
        val container = FrameLayout(this).apply {
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            setBackgroundColor(android.graphics.Color.TRANSPARENT)
        }

        // Create or reuse FlutterView
        if (flutterView == null) {
            android.util.Log.d("GujaratiIME", "Creating new FlutterView")
            flutterView = FlutterView(this, FlutterTextureView(this)).also { view ->
                // Attach to engine BEFORE setting layout params
                view.attachToFlutterEngine(engine)
                android.util.Log.d("GujaratiIME", "FlutterView attached to engine")
                
                // Set layout to fill container
                view.layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
            }
        } else {
            android.util.Log.d("GujaratiIME", "Reusing existing FlutterView")
            if (flutterView?.parent != null) {
                (flutterView?.parent as? ViewGroup)?.removeView(flutterView)
            }
            // Ensure it's still attached
            if (flutterView?.attachedFlutterEngine == null) {
                flutterView?.attachToFlutterEngine(engine)
                android.util.Log.d("GujaratiIME", "Re-attached FlutterView to engine")
            }
        }

        // Remove from previous parent if any
        (flutterView?.parent as? ViewGroup)?.removeView(flutterView)
        
        // Add FlutterView to container
        flutterView?.let { container.addView(it) }
        android.util.Log.d("GujaratiIME", "FlutterView added to container")

        // Native fallback label shown until Flutter draws the first frame.
        loadingOverlay = TextView(this).apply {
            text = "ગુજરાતી કીબોર્ડ લોડ થઈ રહ્યું છે..."
            setTextColor(android.graphics.Color.parseColor("#E5E5EA"))
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(24, 16, 24, 16)
            setBackgroundColor(android.graphics.Color.parseColor("#AA1C1C1E"))
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
            visibility = View.VISIBLE
        }
        loadingOverlay?.let { container.addView(it) }
        android.util.Log.d("GujaratiIME", "Native loading overlay added")

        if (engine.renderer.isDisplayingFlutterUi) {
            android.util.Log.d("GujaratiIME", "Flutter UI already displayed; hiding loading overlay immediately")
            loadingOverlay?.visibility = View.GONE
        }

        // If first frame still not rendered after timeout, log stall details.
        mainHandler.postDelayed({
            if (loadingOverlay?.visibility == View.VISIBLE) {
                android.util.Log.e(
                    "GujaratiIME",
                    "Flutter first frame timeout: overlay still visible after 3000ms"
                )
            }
        }, 3000)

        // Resume Flutter lifecycle
        engine.lifecycleChannel.appIsResumed()
        android.util.Log.d("GujaratiIME", "Flutter engine resumed")

        notifyFlutterPanelHeight(actualKeyboardHeightDp)

        keyboardContainer = container
        android.util.Log.d("GujaratiIME", "onCreateInputView completed successfully")
        return container
    }

    override fun onEvaluateFullscreenMode(): Boolean {
        // Always return false to disable the standard fullscreen extraction mode.
        // This prevents the keyboard from taking over the entire screen in landscape.
        return false
    }

    override fun onEvaluateInputViewShown(): Boolean {
        return true
    }

    override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        android.util.Log.d("GujaratiIME", "onStartInputView called")

        val keyboardHeightDp = resolveKeyboardHeightDp()
        requestedKeyboardHeightPx = clampRequestedKeyboardHeightPx(dpToPx(keyboardHeightDp))
        val actualKeyboardHeightDp = pxToDp(requestedKeyboardHeightPx)
        
        flutterEngine?.lifecycleChannel?.appIsResumed()
        notifyFlutterPanelHeight(actualKeyboardHeightDp)

        // Update context to Flutter side
        val textBefore = currentInputConnection
            ?.getTextBeforeCursor(200, 0)
            ?.toString() ?: ""
        try {
            methodChannel?.invokeMethod("updateContext", textBefore)
            dispatchClipboardText()
        } catch (e: Exception) {
            android.util.Log.e("GujaratiIME", "Failed to update context", e)
        }
    }

    override fun onFinishInputView(finishingInput: Boolean) {
        super.onFinishInputView(finishingInput)
        android.util.Log.d("GujaratiIME", "onFinishInputView called")
        flutterEngine?.lifecycleChannel?.appIsPaused()
    }

    override fun onStartInput(attribute: EditorInfo?, restarting: Boolean) {
        super.onStartInput(attribute, restarting)
        setExtractViewShown(false)
        setCandidatesViewShown(false)
    }

    override fun onDestroy() {
        android.util.Log.d("GujaratiIME", "onDestroy called")
        clipboardManager?.removePrimaryClipChangedListener(clipboardListener)
        flutterEngine?.renderer?.removeIsDisplayingFlutterUiListener(flutterUiDisplayListener)
        mainHandler.removeCallbacksAndMessages(null)
        flutterView?.detachFromFlutterEngine()
        flutterView = null
        flutterEngine?.destroy()
        flutterEngine = null
        methodChannel = null
        keyboardContainer = null
        loadingOverlay = null
        clipboardManager = null
        super.onDestroy()
    }

    override fun onComputeInsets(outInsets: InputMethodService.Insets) {
        super.onComputeInsets(outInsets)
        val windowHeight = window?.window?.decorView?.height ?: 0
        if (windowHeight <= 0) return

        if (modalTouchBlockingEnabled) {
            outInsets.contentTopInsets = 0
            outInsets.visibleTopInsets = 0
            outInsets.touchableInsets = InputMethodService.Insets.TOUCHABLE_INSETS_REGION
            outInsets.touchableRegion.set(0, 0, resources.displayMetrics.widthPixels, windowHeight)
            return
        }

        val desiredHeight = if (requestedKeyboardHeightPx > 0) {
            requestedKeyboardHeightPx
        } else {
            clampRequestedKeyboardHeightPx(dpToPx(resolveKeyboardHeightDp()))
        }

        val keyboardHeight = clampRequestedKeyboardHeightPx(desiredHeight).coerceAtMost(windowHeight)
        val calculatedTop = (windowHeight - keyboardHeight).coerceAtLeast(0)
        val isLandscape =
            resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        // Guard band to absorb near-edge taps that can leak to the app behind
        // the IME on some OEM builds.
        val touchGuardTop = (calculatedTop - dpToPx(if (isLandscape) 12 else 18)).coerceAtLeast(0)

        outInsets.contentTopInsets = calculatedTop
        outInsets.visibleTopInsets = calculatedTop
        outInsets.touchableInsets = InputMethodService.Insets.TOUCHABLE_INSETS_REGION
        outInsets.touchableRegion.set(0, touchGuardTop, resources.displayMetrics.widthPixels, windowHeight)

        android.util.Log.d(
            "GujaratiIME",
            "Insets calculated: windowHeight=$windowHeight, keyboardHeight=$keyboardHeight, top=$calculatedTop, touchTop=$touchGuardTop"
        )
    }
}
