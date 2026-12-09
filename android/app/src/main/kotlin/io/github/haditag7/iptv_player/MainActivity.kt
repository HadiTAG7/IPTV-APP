package io.github.haditag7.iptv_player

import android.app.ActivityManager
import android.app.PictureInPictureParams
import android.app.UiModeManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.MediaCodecList
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Rational
import android.view.Display
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hosts Flutter and answers `app/device` → `getCaps` with the device facts the
 * Dart side uses to pick the TV/phone shell, Lite mode and player engines.
 * Every field is read independently, so one failing API never hides the rest.
 */
class MainActivity : FlutterActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pipChannel: MethodChannel? = null
    private var updateChannel: MethodChannel? = null
    private var castChannel: MethodChannel? = null
    private var multicastLock: WifiManager.MulticastLock? = null
    private var pipEligible = false

    /** Wi-Fi drops multicast (mDNS/SSDP) unless a lock is held: TV search needs it. */
    private fun acquireMulticast() = safe(Unit) {
        if (multicastLock?.isHeld == true) return@safe
        val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            ?: return@safe
        multicastLock = wifi.createMulticastLock("iptv-cast").also {
            it.setReferenceCounted(false)
            it.acquire()
        }
    }

    private fun releaseMulticast() = safe(Unit) {
        multicastLock?.takeIf { it.isHeld }?.release()
        multicastLock = null
    }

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
        updateChannel?.setMethodCallHandler(null)
        updateChannel = null
        castChannel?.setMethodCallHandler(null)
        castChannel = null
        releaseMulticast()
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
        castChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app/cast").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "acquireMulticast" -> {
                        acquireMulticast()
                        result.success(null)
                    }
                    "releaseMulticast" -> {
                        releaseMulticast()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        updateChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "canRequestPackageInstalls" -> result.success(canInstallUnknownApps())
                    "openInstallPermissionSettings" -> result.success(openUnknownAppSourcesSettings())
                    "openReleasePage" -> {
                        val url = (call.arguments as? Map<*, *>)?.get("url") as? String
                        result.success(url != null && openReleasePage(url))
                    }
                    "installApk" -> {
                        val path = (call.arguments as? Map<*, *>)?.get("path") as? String
                        if (path.isNullOrBlank()) {
                            result.success(mapOf("status" to "invalidFile", "message" to "Missing APK path"))
                        } else {
                            Thread {
                                val outcome = validateAndPrepareApk(path)
                                mainHandler.post {
                                    val file = outcome.file
                                    if (file == null) {
                                        result.success(
                                            mapOf(
                                                "status" to outcome.status,
                                                "message" to outcome.message,
                                            ),
                                        )
                                    } else {
                                        result.success(launchApkInstaller(file))
                                    }
                                }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun canInstallUnknownApps(): Boolean =
        safe(false) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                applicationContext.packageManager.canRequestPackageInstalls()
            } else {
                true
            }
        }

    /** Opens an official GitHub release link in the browser (nothing else). */
    private fun openReleasePage(url: String): Boolean = safe(false) {
        val uri = Uri.parse(url)
        if (uri.scheme != "https" || uri.host != "github.com" ||
            !(uri.path ?: "").startsWith("/HadiTAG7/IPTV-APP/releases")
        ) {
            return@safe false
        }
        startActivity(Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    }

    private fun openUnknownAppSourcesSettings(): Boolean {
        if (isFinishing || isDestroyed) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val perAppIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${applicationContext.packageName}"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(perAppIntent)
                return true
            } catch (_: ActivityNotFoundException) {
                // Some TV builds omit the per-app page; fall through to Security settings.
            } catch (_: Throwable) {
                return false
            }
        }
        return try {
            startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (_: Throwable) {
            false
        }
    }

    private data class ApkCheckOutcome(
        val file: File? = null,
        val status: String = "failed",
        val message: String? = null,
    )

    private fun validateAndPrepareApk(rawPath: String): ApkCheckOutcome =
        safe(ApkCheckOutcome(status = "failed", message = "Could not inspect APK")) {
            val updatesDir = File(applicationContext.cacheDir, UPDATES_DIR_NAME).canonicalFile
            val apkFile = File(rawPath).canonicalFile
            if (apkFile.parentFile != updatesDir || !apkFile.isFile || !apkFile.name.endsWith(".apk") || apkFile.length() <= 0L) {
                return ApkCheckOutcome(status = "invalidFile", message = "APK must reside inside cache/updates")
            }
            val pm = applicationContext.packageManager
            val archiveInfo = readArchivePackageInfo(pm, apkFile.path)
                ?: return ApkCheckOutcome(status = "invalidFile", message = "Unreadable APK archive")
            if (archiveInfo.packageName != applicationContext.packageName) {
                return ApkCheckOutcome(
                    status = "packageMismatch",
                    message = "APK package does not match installed application",
                )
            }
            val installedInfo = readInstalledPackageInfo(pm, applicationContext.packageName)
            if (installedInfo != null) {
                val archiveCode = packageVersionCode(archiveInfo)
                val installedCode = packageVersionCode(installedInfo)
                if (archiveCode > 0L && installedCode > 0L && archiveCode < installedCode) {
                    return ApkCheckOutcome(
                        status = "downgrade",
                        message = "APK versionCode $archiveCode is older than installed $installedCode",
                    )
                }
            }
            ApkCheckOutcome(file = apkFile, status = "ok")
        }

    private fun launchApkInstaller(apkFile: File): Map<String, Any?> {
        if (!canInstallUnknownApps()) {
            return mapOf("status" to "permissionRequired")
        }
        if (isFinishing || isDestroyed) {
            return mapOf("status" to "failed", "message" to "Activity unavailable")
        }
        return try {
            val authority = "${applicationContext.packageName}$UPDATE_FILE_PROVIDER_SUFFIX"
            val apkUri = FileProvider.getUriForFile(this, authority, apkFile)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(apkUri, APK_MIME_TYPE)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            mapOf("status" to "launched")
        } catch (_: ActivityNotFoundException) {
            mapOf("status" to "noInstallerActivity")
        } catch (error: SecurityException) {
            mapOf("status" to "permissionRequired", "message" to error.message)
        } catch (error: Throwable) {
            mapOf("status" to "failed", "message" to error.message)
        }
    }

    private fun readArchivePackageInfo(pm: PackageManager, apkPath: String): PackageInfo? =
        safe(null) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageArchiveInfo(apkPath, PackageManager.PackageInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageArchiveInfo(apkPath, 0)
            }
        }

    private fun readInstalledPackageInfo(pm: PackageManager, pkg: String): PackageInfo? =
        safe(null) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(pkg, 0)
            }
        }

    private fun packageVersionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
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
        const val UPDATE_CHANNEL = "app/update"
        const val UPDATES_DIR_NAME = "updates"
        const val UPDATE_FILE_PROVIDER_SUFFIX = ".update_file_provider"
        const val APK_MIME_TYPE = "application/vnd.android.package-archive"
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
