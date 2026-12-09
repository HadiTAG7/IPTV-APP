package io.github.haditag7.iptv_player

import android.app.ActivityManager
import android.app.PictureInPictureParams
import android.app.UiModeManager
import android.content.Context
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.MediaCodecList
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Rational
import android.view.Display
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts Flutter and answers `app/device` → `getCaps` with the device facts the
 * Dart side uses to pick the TV/phone shell, Lite mode and player engines.
 * Every field is read independently, so one failing API never hides the rest.
 */
class MainActivity : FlutterActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pipChannel: MethodChannel? = null
    private var pipEligible = false

    private fun supportsPip(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    @android.annotation.TargetApi(Build.VERSION_CODES.O)
    private fun pipParams(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder().setAspectRatio(Rational(16, 9))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) builder.setAutoEnterEnabled(pipEligible)
        return builder.build()
    }

    private fun setPipEligible(eligible: Boolean) {
        pipEligible = eligible && supportsPip()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && supportsPip()) {
            safe(Unit) { setPictureInPictureParams(pipParams()) }
        }
    }

    private fun enterPip(): Boolean = safe(false) {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && pipEligible &&
            !isFinishing && enterPictureInPictureMode(pipParams())
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Android 12+ handles Home (including gesture navigation) through auto-enter.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && pipEligible) enterPip()
    }

    override fun onPictureInPictureModeChanged(inPip: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(inPip, newConfig)
        pipChannel?.invokeMethod("modeChanged", inPip)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        setPipEligible(false)
        pipChannel?.setMethodCallHandler(null)
        pipChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pipChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app/player/pip").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "setEligible" -> {
                        setPipEligible(call.arguments == true)
                        result.success(null)
                    }
                    "enter" -> result.success(enterPip())
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // MediaCodecList can take a while on cheap boxes; keep it off the UI thread.
                    "getCaps" ->
                        Thread {
                            val caps = readCaps()
                            mainHandler.post { result.success(caps) }
                        }.start()
                    else -> result.notImplemented()
                }
            }
    }

    private fun readCaps(): Map<String, Any?> {
        val pm = applicationContext.packageManager
        val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memory = safe(null) { ActivityManager.MemoryInfo().also { am?.getMemoryInfo(it) } }
        return mapOf(
            "uiModeTv" to safe(false) {
                val ui = getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
                ui?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
            },
            "leanback" to safe(false) { pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK) },
            "fireTv" to safe(false) { pm.hasSystemFeature(FEATURE_FIRE_TV) },
            "touch" to safe(false) { pm.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN) },
            "totalRamMb" to safe(0) { ((memory?.totalMem ?: 0L) / (1024L * 1024L)).toInt() },
            "isLowRamDevice" to safe(false) { am?.isLowRamDevice ?: false },
            "cpuCount" to safe(0) { Runtime.getRuntime().availableProcessors() },
            "hardware" to safe("") { Build.HARDWARE ?: "" },
            "socManufacturer" to safe(null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) Build.SOC_MANUFACTURER else null
            },
            "supportedAbis" to safe(emptyList()) { Build.SUPPORTED_ABIS.toList() },
            "decoders" to readDecoders(),
            "pictureInPicture" to safe(false) { supportsPip() },
            "avcDecoderInstances" to safe(0) {
                MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
                    .firstOrNull { !it.isEncoder && "video/avc" in it.supportedTypes }
                    ?.getCapabilitiesForType("video/avc")?.maxSupportedInstances ?: 0
            },
            "sdkInt" to safe(0) { Build.VERSION.SDK_INT },
            "model" to safe("") { Build.MODEL ?: "" },
            "manufacturer" to safe("") { Build.MANUFACTURER ?: "" },
            "hdrTypes" to readHdrTypes(),
        )
    }

    /**
     * HDR formats the current display can show, as stable names
     * (`dolbyVision`, `hdr10`, `hlg`, `hdr10Plus`); empty when unknown.
     */
    private fun readHdrTypes(): List<String> =
        safe(emptyList()) {
            val current: Display? =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    this.display
                } else {
                    @Suppress("DEPRECATION")
                    windowManager.defaultDisplay
                }
            @Suppress("DEPRECATION")
            val types = current?.hdrCapabilities?.supportedHdrTypes ?: IntArray(0)
            types.map(::hdrTypeName).filterNotNull().distinct()
        }

    private fun hdrTypeName(type: Int): String? =
        when (type) {
            Display.HdrCapabilities.HDR_TYPE_DOLBY_VISION -> "dolbyVision"
            Display.HdrCapabilities.HDR_TYPE_HDR10 -> "hdr10"
            Display.HdrCapabilities.HDR_TYPE_HLG -> "hlg"
            HDR_TYPE_HDR10_PLUS -> "hdr10Plus"
            else -> null
        }

    /** Whether a non-encoder codec claims each MIME type in [DECODER_MIMES]. */
    private fun readDecoders(): Map<String, Boolean> {
        val types: Set<String> =
            safe(emptySet()) {
                MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
                    .filter { !it.isEncoder }
                    .flatMap { info -> safe(emptyList()) { info.supportedTypes.toList() } }
                    .map { it.lowercase() }
                    .toSet()
            }
        return DECODER_MIMES.associateWith { types.contains(it.lowercase()) }
    }

    private inline fun <T> safe(fallback: T, block: () -> T): T =
        try {
            block()
        } catch (error: Throwable) {
            fallback
        }

    private companion object {
        const val CHANNEL = "app/device"
        const val FEATURE_FIRE_TV = "amazon.hardware.fire_tv"

        /** `Display.HdrCapabilities.HDR_TYPE_HDR10_PLUS` (API 29), inlined for API 24. */
        const val HDR_TYPE_HDR10_PLUS = 4
        val DECODER_MIMES =
            listOf(
                "audio/ac3",
                "audio/eac3",
                "audio/vnd.dts",
                "audio/mpeg-L2",
                "video/hevc",
                "video/mpeg2",
            )
    }
}
