package com.toanbb.vie_lich

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.wallpaper.WallpaperService
import android.text.TextPaint
import android.text.TextUtils
import android.view.Choreographer
import android.view.SurfaceHolder
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.Random
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

class CalendarWallpaperService : WallpaperService() {

    companion object {
        const val ACTION_CONFIG_CHANGED = "com.toanbb.vie_lich.WALLPAPER_CONFIG_CHANGED"
        private const val PREFS_NAME = "vie_lich_live_wallpaper"
        private const val KEY_LAST_DATE = "last_shown_date"

        private const val CANON_STAGE_W = 288f
        private const val CANON_CARD_W = 204f

        private const val TEAR_MS = 420f
        private const val FALL_MS = 1500f
        private const val TOTAL_TEAR_MS = TEAR_MS + FALL_MS
        private const val FOCAL = 760f
        private const val MESH_NX = 12
        private const val MESH_NY = 14
    }

    override fun onCreateEngine(): Engine = CalendarEngine()

    private data class ThemeSpec(
        val id: String,
        val wall1: Int,
        val wall2: Int,
        val spine: Int,
        val spineInk: Int,
        val rivet: Int,
        val paper: Int,
        val paperStack1: Int,
        val paperStack2: Int,
        val rule: Int,
        val ink: Int,
        val inkMuted: Int,
        val accent: Int,
        val auspicious: Int,
        val zodiacSlug: String? = null
    ) {
        companion object {
            private fun zodiac(id: String, slug: String) = ThemeSpec(
                id = id,
                wall1 = 0xFF450506.toInt(),
                wall2 = 0xFF280203.toInt(),
                spine = 0xFF8F2622.toInt(),
                spineInk = 0xFFFBF4E6.toInt(),
                rivet = 0xFFD8B572.toInt(),
                paper = 0xFFFDFAF2.toInt(),
                paperStack1 = 0xFFF2EAD8.toInt(),
                paperStack2 = 0xFFE6DAC2.toInt(),
                rule = 0xFFD9CCB4.toInt(),
                ink = 0xFF272019.toInt(),
                inkMuted = 0xFF6E6253.toInt(),
                accent = 0xFFA62622.toInt(),
                auspicious = 0xFF8B5A1E.toInt(),
                zodiacSlug = slug
            )

            val ALL = listOf(
                ThemeSpec(
                    id = "giay_do",
                    wall1 = 0xFFEFE7D8.toInt(),
                    wall2 = 0xFFE3D6C0.toInt(),
                    spine = 0xFF8F2622.toInt(),
                    spineInk = 0xFFFBF4E6.toInt(),
                    rivet = 0xFFD8B572.toInt(),
                    paper = 0xFFFDFAF2.toInt(),
                    paperStack1 = 0xFFF2EAD8.toInt(),
                    paperStack2 = 0xFFE6DAC2.toInt(),
                    rule = 0xFFD9CCB4.toInt(),
                    ink = 0xFF272019.toInt(),
                    inkMuted = 0xFF6E6253.toInt(),
                    accent = 0xFFA62622.toInt(),
                    auspicious = 0xFF8B5A1E.toInt()
                ),
                ThemeSpec(
                    id = "men_ngoc",
                    wall1 = 0xFFE4EDE8.toInt(),
                    wall2 = 0xFFCEDFD6.toInt(),
                    spine = 0xFF26594C.toInt(),
                    spineInk = 0xFFF1F8F4.toInt(),
                    rivet = 0xFFC9B583.toInt(),
                    paper = 0xFFF9FCFB.toInt(),
                    paperStack1 = 0xFFEAF2EE.toInt(),
                    paperStack2 = 0xFFD8E6DF.toInt(),
                    rule = 0xFFC5D8CF.toInt(),
                    ink = 0xFF1A2E27.toInt(),
                    inkMuted = 0xFF557066.toInt(),
                    accent = 0xFF21594B.toInt(),
                    auspicious = 0xFF2D6A4F.toInt()
                ),
                ThemeSpec(
                    id = "muc_tau",
                    wall1 = 0xFF16181E.toInt(),
                    wall2 = 0xFF0F1116.toInt(),
                    spine = 0xFF7B232A.toInt(),
                    spineInk = 0xFFF6EBE8.toInt(),
                    rivet = 0xFFC6A15B.toInt(),
                    paper = 0xFF1E2129.toInt(),
                    paperStack1 = 0xFF272B35.toInt(),
                    paperStack2 = 0xFF171920.toInt(),
                    rule = 0xFF343946.toInt(),
                    ink = 0xFFEBE8E0.toInt(),
                    inkMuted = 0xFF989BA6.toInt(),
                    accent = 0xFFE0625C.toInt(),
                    auspicious = 0xFFD4A459.toInt()
                ),
                ThemeSpec(
                    id = "phan_dao",
                    wall1 = 0xFFF4E6E1.toInt(),
                    wall2 = 0xFFE6CFC7.toInt(),
                    spine = 0xFF9C333F.toInt(),
                    spineInk = 0xFFFDF3F4.toInt(),
                    rivet = 0xFFDEC089.toInt(),
                    paper = 0xFFFFFCFA.toInt(),
                    paperStack1 = 0xFFF4E7E3.toInt(),
                    paperStack2 = 0xFFE7D5CF.toInt(),
                    rule = 0xFFDFC8C0.toInt(),
                    ink = 0xFF352020.toInt(),
                    inkMuted = 0xFF785B59.toInt(),
                    accent = 0xFFA63240.toInt(),
                    auspicious = 0xFF8E4B2A.toInt()
                ),
                zodiac("con_giap_ty", "ty"),
                zodiac("con_giap_suu", "suu"),
                zodiac("con_giap_dan", "dan"),
                zodiac("con_giap_mao", "mao"),
                zodiac("con_giap_thin", "thin"),
                zodiac("con_giap_ti", "ti"),
                zodiac("con_giap_ngo", "ngo"),
                zodiac("con_giap_mui", "mui"),
                zodiac("con_giap_than", "than"),
                zodiac("con_giap_dau", "dau"),
                zodiac("con_giap_tuat", "tuat"),
                zodiac("con_giap_hoi", "hoi")
            )

            fun byId(id: String?): ThemeSpec = ALL.firstOrNull { it.id == id } ?: ALL.first()
        }
    }

    private data class WallpaperConfig(
        val themeId: String = "giay_do",
        val centerX: Float = 0.50f,
        val centerY: Float = 0.55f,
        val scale: Float = 0.80f
    ) {
        val theme: ThemeSpec get() = ThemeSpec.byId(themeId)
    }

    private data class DayData(
        val dateKey: String,
        val solarDay: Int,
        val solarMonth: Int,
        val solarYear: Int,
        val weekday: String,
        val lunarDay: Int,
        val lunarMonth: Int,
        val isLeapMonth: Boolean,
        val canChiDay: String,
        val canChiYear: String,
        val dayBadge: String,
        val isAuspicious: Boolean,
        val eventTitle: String,
        val eventMeta: String
    ) {
        val lunarMonthLabel: String
            get() = "Tháng $lunarMonth${if (isLeapMonth) " nhuận" else ""} âm"
    }

    private data class FlutterPose(
        val x: Float,
        val y: Float,
        val z: Float,
        val rz: Float,
        val rx: Float,
        val ry: Float,
        val op: Float
    )

    private class PaperVertex {
        var wx = 0f
        var wy = 0f
        var wz = 0f
        var sx = 0f
        var sy = 0f
    }

    private data class TriItem(
        val p0: PaperVertex,
        val p1: PaperVertex,
        val p2: PaperVertex,
        val u0: Float,
        val v0: Float,
        val u1: Float,
        val v1: Float,
        val u2: Float,
        val v2: Float,
        val z: Float
    )

    private inner class CalendarEngine : Engine(), Choreographer.FrameCallback {
        private val mainHandler = Handler(Looper.getMainLooper())
        private val dateFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)

        private var config = WallpaperConfig()
        private var daysMap: Map<String, DayData> = emptyMap()
        private var surfaceW = 0
        private var surfaceH = 0
        private var visible = false
        private var receiversRegistered = false

        private var bgBitmap: Bitmap? = null
        private var bgKey = ""

        private var tearFrontBitmap: Bitmap? = null
        private var tearBackBitmap: Bitmap? = null
        private var tearFrontShader: BitmapShader? = null
        private var tearBackShader: BitmapShader? = null
        private var isTearing = false
        private var tearStartNanos = 0L
        private var previewTearShown = false

        private val grid: Array<Array<PaperVertex>> =
            Array(MESH_NY + 1) { Array(MESH_NX + 1) { PaperVertex() } }
        private val triList = ArrayList<TriItem>(MESH_NX * MESH_NY * 2)

        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val textPaint = TextPaint(Paint.ANTI_ALIAS_FLAG)
        private val dashPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
        }
        private val shaderPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val colorVertPaint = Paint(Paint.ANTI_ALIAS_FLAG)

        private val serifBold = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        private val sansRegular = Typeface.create(Typeface.SANS_SERIF, Typeface.NORMAL)
        private val sansBold = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)

        private val configReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                reloadData()
                drawStatic()
            }
        }

        private val dateReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (visible) {
                    checkDateAndRender()
                }
            }
        }

        private val previewDemoRunnable = Runnable {
            if (visible && isPreview && !previewTearShown && !isTearing) {
                previewTearShown = true
                val cal = Calendar.getInstance()
                val todayKey = dateFormat.format(cal.time)
                cal.add(Calendar.DAY_OF_YEAR, -1)
                val yesterdayKey = dateFormat.format(cal.time)
                startTearAnimation(yesterdayKey, todayKey)
            }
        }

        override fun onCreate(surfaceHolder: SurfaceHolder?) {
            super.onCreate(surfaceHolder)
            reloadData()
            registerReceivers()
        }

        private fun registerReceivers() {
            if (receiversRegistered) return
            val configFilter = IntentFilter(ACTION_CONFIG_CHANGED)
            val dateFilter = IntentFilter().apply {
                addAction(Intent.ACTION_DATE_CHANGED)
                addAction(Intent.ACTION_TIME_CHANGED)
                addAction(Intent.ACTION_TIMEZONE_CHANGED)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(configReceiver, configFilter, Context.RECEIVER_NOT_EXPORTED)
                registerReceiver(dateReceiver, dateFilter, Context.RECEIVER_EXPORTED)
            } else {
                registerReceiver(configReceiver, configFilter)
                registerReceiver(dateReceiver, dateFilter)
            }
            receiversRegistered = true
        }

        private fun unregisterReceivers() {
            if (!receiversRegistered) return
            try {
                unregisterReceiver(configReceiver)
            } catch (_: Exception) {
            }
            try {
                unregisterReceiver(dateReceiver)
            } catch (_: Exception) {
            }
            receiversRegistered = false
        }

        override fun onSurfaceChanged(holder: SurfaceHolder?, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            surfaceW = width
            surfaceH = height
            invalidateBg()
            stopTearAnimation()
            drawStatic()
        }

        override fun onVisibilityChanged(isVisible: Boolean) {
            super.onVisibilityChanged(isVisible)
            visible = isVisible
            if (isVisible) {
                reloadData()
                checkDateAndRender()
            } else {
                mainHandler.removeCallbacks(previewDemoRunnable)
                stopTearAnimation()
            }
        }

        override fun onDestroy() {
            mainHandler.removeCallbacks(previewDemoRunnable)
            stopTearAnimation()
            unregisterReceivers()
            invalidateBg()
            super.onDestroy()
        }

        private fun invalidateBg() {
            bgBitmap?.recycle()
            bgBitmap = null
            bgKey = ""
        }

        private fun reloadData() {
            config = loadConfig()
            daysMap = loadDaysMap()
        }

        private fun loadConfig(): WallpaperConfig {
            val file = File(filesDir, "wallpaper_config.json")
            if (!file.exists()) return WallpaperConfig()
            return try {
                val obj = JSONObject(file.readText())
                val themeId = ThemeSpec.byId(obj.optString("themeId", "giay_do")).id
                val cx = clampFinite(obj.optDouble("centerX", 0.50).toFloat(), 0.16f, 0.84f, 0.50f)
                val cy = clampFinite(obj.optDouble("centerY", 0.55).toFloat(), 0.22f, 0.82f, 0.55f)
                val sc = clampFinite(obj.optDouble("scale", 0.80).toFloat(), 0.50f, 1.25f, 0.80f)
                WallpaperConfig(themeId, cx, cy, sc)
            } catch (_: Exception) {
                WallpaperConfig()
            }
        }

        private fun clampFinite(v: Float, minV: Float, maxV: Float, fallback: Float): Float {
            return if (v.isFinite()) v.coerceIn(minV, maxV) else fallback
        }

        private fun loadDaysMap(): Map<String, DayData> {
            val file = File(filesDir, "wallpaper_days.json")
            if (!file.exists()) return emptyMap()
            return try {
                val arr = JSONArray(file.readText())
                val map = HashMap<String, DayData>(arr.length())
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val key = o.optString("dateKey", "")
                    if (key.isEmpty()) continue
                    map[key] = DayData(
                        dateKey = key,
                        solarDay = o.optInt("solarDay", 1),
                        solarMonth = o.optInt("solarMonth", 1),
                        solarYear = o.optInt("solarYear", 2026),
                        weekday = o.optString("weekday", "Thứ Hai"),
                        lunarDay = o.optInt("lunarDay", 0),
                        lunarMonth = o.optInt("lunarMonth", 0),
                        isLeapMonth = o.optBoolean("isLeapMonth", false),
                        canChiDay = o.optString("canChiDay", ""),
                        canChiYear = o.optString("canChiYear", ""),
                        dayBadge = o.optString("dayBadge", ""),
                        isAuspicious = o.optBoolean("isAuspicious", false),
                        eventTitle = o.optString("eventTitle", ""),
                        eventMeta = o.optString("eventMeta", "")
                    )
                }
                map
            } catch (_: Exception) {
                emptyMap()
            }
        }

        private fun dayForKey(dateKey: String): DayData {
            daysMap[dateKey]?.let { return it }
            val cal = Calendar.getInstance()
            try {
                dateFormat.parse(dateKey)?.let { cal.time = it }
            } catch (_: Exception) {
            }
            val dow = cal.get(Calendar.DAY_OF_WEEK)
            val thu = when (dow) {
                Calendar.MONDAY -> "Thứ Hai"
                Calendar.TUESDAY -> "Thứ Ba"
                Calendar.WEDNESDAY -> "Thứ Tư"
                Calendar.THURSDAY -> "Thứ Năm"
                Calendar.FRIDAY -> "Thứ Sáu"
                Calendar.SATURDAY -> "Thứ Bảy"
                else -> "Chủ Nhật"
            }
            return DayData(
                dateKey = dateKey,
                solarDay = cal.get(Calendar.DAY_OF_MONTH),
                solarMonth = cal.get(Calendar.MONTH) + 1,
                solarYear = cal.get(Calendar.YEAR),
                weekday = thu,
                lunarDay = 0,
                lunarMonth = 0,
                isLeapMonth = false,
                canChiDay = "",
                canChiYear = "",
                dayBadge = "Mở VIE Lịch để đồng bộ",
                isAuspicious = false,
                eventTitle = "VIE Lịch",
                eventMeta = ""
            )
        }

        private fun isAnimationEnabled(): Boolean {
            return try {
                Settings.Global.getFloat(
                    contentResolver,
                    Settings.Global.ANIMATOR_DURATION_SCALE,
                    1f
                ) > 0f
            } catch (_: Exception) {
                true
            }
        }

        private fun checkDateAndRender() {
            val todayKey = dateFormat.format(Calendar.getInstance().time)
            if (isPreview) {
                drawStatic()
                if (!previewTearShown && isAnimationEnabled()) {
                    mainHandler.removeCallbacks(previewDemoRunnable)
                    mainHandler.postDelayed(previewDemoRunnable, 350L)
                }
                return
            }

            val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val lastShown = prefs.getString(KEY_LAST_DATE, null)
            if (lastShown == null) {
                prefs.edit().putString(KEY_LAST_DATE, todayKey).apply()
                drawStatic()
                return
            }

            if (lastShown != todayKey) {
                prefs.edit().putString(KEY_LAST_DATE, todayKey).apply()
                if (isAnimationEnabled()) {
                    startTearAnimation(lastShown, todayKey)
                } else {
                    drawStatic()
                }
            } else if (!isTearing) {
                drawStatic()
            }
        }

        private fun ensureBackground(theme: ThemeSpec): Bitmap? {
            if (surfaceW <= 0 || surfaceH <= 0) return null
            val imgFile = theme.zodiacSlug?.let { File(filesDir, "wallpapers/con_giap/$it.png") }
            val stamp = if (imgFile != null && imgFile.exists()) imgFile.lastModified() else 0L
            val key = "${surfaceW}x${surfaceH}_${theme.id}_$stamp"
            val current = bgBitmap
            if (current != null && !current.isRecycled && bgKey == key) {
                return current
            }
            bgBitmap?.recycle()
            val bmp = Bitmap.createBitmap(surfaceW, surfaceH, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            val grad = Paint().apply {
                shader = LinearGradient(
                    surfaceW * 0.46f, 0f,
                    surfaceW * 0.54f, surfaceH.toFloat(),
                    theme.wall1, theme.wall2,
                    Shader.TileMode.CLAMP
                )
            }
            c.drawRect(0f, 0f, surfaceW.toFloat(), surfaceH.toFloat(), grad)

            if (imgFile != null) {
                if (imgFile.exists() && imgFile.length() > 8L) {
                    try {
                        val src = BitmapFactory.decodeFile(imgFile.absolutePath)
                        if (src != null) {
                            val scale = max(
                                surfaceW.toFloat() / src.width.toFloat(),
                                surfaceH.toFloat() / src.height.toFloat()
                            )
                            val dx = (surfaceW - src.width * scale) / 2f
                            val dy = (surfaceH - src.height * scale) / 2f
                            val matrix = Matrix().apply {
                                setScale(scale, scale)
                                postTranslate(dx, dy)
                            }
                            val imgPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                            c.drawBitmap(src, matrix, imgPaint)
                            src.recycle()
                        }
                    } catch (_: Exception) {
                    }
                }
            } else {
                // Subtle tiled paper grain (128x128)
                val grainTile = Bitmap.createBitmap(128, 128, Bitmap.Config.ARGB_8888)
                val gc = Canvas(grainTile)
                val rng = Random(2026L)
                val gp = Paint()
                for (i in 0 until 420) {
                    val x = rng.nextFloat() * 128f
                    val y = rng.nextFloat() * 128f
                    gp.color = if (rng.nextBoolean()) {
                        Color.argb(10, 0, 0, 0)
                    } else {
                        Color.argb(12, 255, 255, 255)
                    }
                    gc.drawPoint(x, y, gp)
                }
                val grainPaint = Paint().apply {
                    shader = BitmapShader(grainTile, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT)
                }
                c.drawRect(0f, 0f, surfaceW.toFloat(), surfaceH.toFloat(), grainPaint)
                grainTile.recycle()
            }

            bgBitmap = bmp
            bgKey = key
            return bmp
        }

        private fun computeScaleUnit(): Float {
            val minDim = min(surfaceW, surfaceH).toFloat()
            val targetCardW = minDim * (CANON_CARD_W / CANON_STAGE_W) * config.scale
            return (targetCardW / CANON_CARD_W).coerceAtLeast(0.5f)
        }

        private fun drawStatic() {
            val todayKey = dateFormat.format(Calendar.getInstance().time)
            renderFrame(dayForKey(todayKey), tearMs = -1f)
        }

        private fun startTearAnimation(fromKey: String, toKey: String) {
            if (surfaceW <= 0 || surfaceH <= 0) {
                drawStatic()
                return
            }
            stopTearAnimation()

            val u = computeScaleUnit()
            val sheetW = (CANON_CARD_W * u).toInt().coerceAtLeast(64)
            val sheetH = (measureCanonSheetHeight() * u).toInt().coerceAtLeast(80)
            val theme = config.theme
            val oldDay = dayForKey(fromKey)

            val front = Bitmap.createBitmap(sheetW, sheetH, Bitmap.Config.ARGB_8888)
            val fc = Canvas(front)
            drawRaggedSheet(fc, oldDay, theme, u, sheetW.toFloat(), sheetH.toFloat())

            val back = Bitmap.createBitmap(sheetW, sheetH, Bitmap.Config.ARGB_8888)
            val bc = Canvas(back)
            bc.drawColor(theme.paperStack1)
            val tint = Paint().apply {
                color = theme.paper
                alpha = 165
            }
            bc.drawRect(0f, 0f, sheetW.toFloat(), sheetH.toFloat(), tint)
            val bleed = Paint(Paint.FILTER_BITMAP_FLAG).apply { alpha = 23 }
            bc.drawBitmap(front, 0f, 0f, bleed)
            val border = Paint().apply {
                style = Paint.Style.STROKE
                strokeWidth = max(1f, u)
                color = theme.rule
            }
            bc.drawRect(border.strokeWidth / 2f, border.strokeWidth / 2f,
                sheetW - border.strokeWidth / 2f, sheetH - border.strokeWidth / 2f, border)

            tearFrontBitmap = front
            tearBackBitmap = back
            tearFrontShader = BitmapShader(front, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
            tearBackShader = BitmapShader(back, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)

            isTearing = true
            tearStartNanos = System.nanoTime()
            Choreographer.getInstance().postFrameCallback(this)
        }

        private fun stopTearAnimation() {
            Choreographer.getInstance().removeFrameCallback(this)
            isTearing = false
            tearFrontShader = null
            tearBackShader = null
            tearFrontBitmap?.recycle()
            tearFrontBitmap = null
            tearBackBitmap?.recycle()
            tearBackBitmap = null
        }

        override fun doFrame(frameTimeNanos: Long) {
            if (!visible || !isTearing) {
                stopTearAnimation()
                return
            }
            val elapsedMs = (frameTimeNanos - tearStartNanos) / 1_000_000f
            val todayKey = dateFormat.format(Calendar.getInstance().time)
            if (elapsedMs >= TOTAL_TEAR_MS) {
                stopTearAnimation()
                renderFrame(dayForKey(todayKey), tearMs = -1f)
                return
            }
            renderFrame(dayForKey(todayKey), tearMs = elapsedMs)
            Choreographer.getInstance().postFrameCallback(this)
        }

        private fun measureCanonSheetHeight(): Float = 246f
        private fun measureCanonSpineHeight(): Float = 31f
        private fun measureCanonPerfHeight(): Float = 6f
        private fun measureCanonCardHeight(): Float =
            measureCanonSpineHeight() + measureCanonPerfHeight() + measureCanonSheetHeight()

        private fun renderFrame(today: DayData, tearMs: Float) {
            val holder = surfaceHolder ?: return
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas() ?: return
                val theme = config.theme
                val bg = ensureBackground(theme)
                if (bg != null) {
                    canvas.drawBitmap(bg, 0f, 0f, null)
                } else {
                    canvas.drawColor(theme.wall1)
                }

                val u = computeScaleUnit()
                val cardW = CANON_CARD_W * u
                val spineH = measureCanonSpineHeight() * u
                val perfH = measureCanonPerfHeight() * u
                val sheetH = measureCanonSheetHeight() * u
                val cardH = spineH + perfH + sheetH

                val cardLeft = surfaceW * config.centerX - cardW / 2f
                val cardTop = surfaceH * config.centerY - cardH / 2f
                val sheetTop = cardTop + spineH + perfH

                // 1) Spine
                val spinePath = Path().apply {
                    addRoundRect(
                        RectF(cardLeft, cardTop, cardLeft + cardW, cardTop + spineH),
                        floatArrayOf(4f * u, 4f * u, 4f * u, 4f * u, 0f, 0f, 0f, 0f),
                        Path.Direction.CW
                    )
                }
                paint.style = Paint.Style.FILL
                paint.color = theme.spine
                canvas.drawPath(spinePath, paint)

                // Brass rivets
                val rivetR = 3.5f * u
                val rivetY = cardTop + spineH / 2f
                paint.color = Color.argb(90, 0, 0, 0)
                canvas.drawCircle(cardLeft + 17.5f * u, rivetY + 0.8f * u, rivetR, paint)
                canvas.drawCircle(cardLeft + cardW - 17.5f * u, rivetY + 0.8f * u, rivetR, paint)
                paint.color = theme.rivet
                canvas.drawCircle(cardLeft + 17.5f * u, rivetY, rivetR, paint)
                canvas.drawCircle(cardLeft + cardW - 17.5f * u, rivetY, rivetR, paint)

                textPaint.typeface = sansRegular
                textPaint.color = theme.spineInk
                textPaint.textSize = 12f * u
                textPaint.textAlign = Paint.Align.CENTER
                textPaint.isFakeBoldText = true
                canvas.drawText(
                    "VIE Lịch",
                    cardLeft + cardW / 2f,
                    centerTextY(rivetY, textPaint),
                    textPaint
                )
                textPaint.isFakeBoldText = false

                // 2) Perforation strip
                paint.style = Paint.Style.FILL
                paint.color = theme.paper
                canvas.drawRect(cardLeft, cardTop + spineH, cardLeft + cardW, sheetTop, paint)
                paint.style = Paint.Style.STROKE
                paint.strokeWidth = max(1f, u)
                paint.color = theme.rule
                canvas.drawLine(cardLeft, cardTop + spineH, cardLeft, sheetTop, paint)
                canvas.drawLine(cardLeft + cardW, cardTop + spineH, cardLeft + cardW, sheetTop, paint)
                dashPaint.color = theme.rule
                dashPaint.strokeWidth = max(1f, u)
                dashPaint.pathEffect = DashPathEffect(floatArrayOf(4f * u, 3f * u), 0f)
                canvas.drawLine(cardLeft, sheetTop - 0.5f * u, cardLeft + cardW, sheetTop - 0.5f * u, dashPaint)

                // 3) Stacked bottom shadow layers + today sheet
                drawStackShadow(canvas, cardLeft, sheetTop, cardW, sheetH, theme, u)
                canvas.save()
                canvas.translate(cardLeft, sheetTop)
                drawSheetContent(canvas, today, theme, u, cardW, sheetH)
                canvas.restore()

                // 4) Deformable 3D tearing sheet
                if (tearMs >= 0f && tearFrontShader != null && tearBackShader != null) {
                    drawTearMesh(canvas, tearMs, cardLeft, sheetTop, u, measureCanonSheetHeight())
                }
            } catch (_: Exception) {
            } finally {
                if (canvas != null) {
                    try {
                        holder.unlockCanvasAndPost(canvas)
                    } catch (_: Exception) {
                    }
                }
            }
        }

        private fun drawStackShadow(
            canvas: Canvas,
            left: Float,
            top: Float,
            w: Float,
            h: Float,
            theme: ThemeSpec,
            u: Float
        ) {
            val r = 3f * u
            shadowPaint.style = Paint.Style.FILL
            shadowPaint.color = Color.argb(40, 0, 0, 0)
            shadowPaint.maskFilter = BlurMaskFilter(18f * u, BlurMaskFilter.Blur.NORMAL)
            canvas.drawRoundRect(
                RectF(left + 2f * u, top + 14f * u, left + w - 2f * u, top + h + 16f * u),
                r, r, shadowPaint
            )
            shadowPaint.maskFilter = null

            paint.style = Paint.Style.FILL
            paint.color = theme.rule
            canvas.drawRoundRect(RectF(left, top + 8f * u, left + w, top + h + 8f * u), r, r, paint)
            paint.color = theme.paperStack2
            canvas.drawRoundRect(RectF(left, top + 7f * u, left + w, top + h + 7f * u), r, r, paint)
            paint.color = theme.rule
            canvas.drawRoundRect(RectF(left, top + 4f * u, left + w, top + h + 4f * u), r, r, paint)
            paint.color = theme.paperStack1
            canvas.drawRoundRect(RectF(left, top + 3f * u, left + w, top + h + 3f * u), r, r, paint)
        }

        private fun drawRaggedSheet(
            canvas: Canvas,
            day: DayData,
            theme: ThemeSpec,
            u: Float,
            w: Float,
            h: Float
        ) {
            val path = Path().apply {
                moveTo(0f, 2.2f * u)
                val rng = Random(42L + day.solarDay)
                val teeth = 26
                for (i in 1 until teeth) {
                    val tx = (i.toFloat() / teeth) * w
                    val base = if (i % 2 == 0) 0.4f else 2.8f
                    val ty = max(0f, (base + (rng.nextFloat() - 0.5f) * 0.7f) * u)
                    lineTo(tx, ty)
                }
                lineTo(w, 2.0f * u)
                lineTo(w, h)
                lineTo(0f, h)
                close()
            }
            canvas.save()
            canvas.clipPath(path)
            drawSheetContent(canvas, day, theme, u, w, h)
            canvas.restore()
        }

        private fun drawSheetContent(
            canvas: Canvas,
            day: DayData,
            theme: ThemeSpec,
            u: Float,
            w: Float,
            h: Float
        ) {
            paint.style = Paint.Style.FILL
            paint.color = theme.paper
            canvas.drawRect(0f, 0f, w, h, paint)

            val stroke = max(1f, u)
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = stroke
            paint.color = theme.rule
            canvas.drawLine(stroke / 2f, 0f, stroke / 2f, h, paint)
            canvas.drawLine(w - stroke / 2f, 0f, w - stroke / 2f, h, paint)
            canvas.drawLine(0f, h - stroke / 2f, w, h - stroke / 2f, paint)

            val padX = 15f * u
            val innerW = w - padX * 2f

            // Row 1: Month / Year
            val row1Bottom = 32f * u
            textPaint.typeface = sansBold
            textPaint.color = theme.ink
            textPaint.textSize = 12f * u
            textPaint.textAlign = Paint.Align.LEFT
            canvas.drawText("Tháng ${day.solarMonth}", padX, 20f * u, textPaint)

            textPaint.typeface = sansRegular
            textPaint.color = theme.inkMuted
            textPaint.textAlign = Paint.Align.RIGHT
            canvas.drawText("${day.solarYear}", w - padX, 20f * u, textPaint)

            paint.style = Paint.Style.FILL
            paint.color = theme.rule
            canvas.drawRect(padX, row1Bottom, w - padX, row1Bottom + stroke, paint)

            // Row 2: Big Solar Day & Weekday
            textPaint.typeface = serifBold
            textPaint.color = theme.accent
            textPaint.textSize = 74f * u
            textPaint.textAlign = Paint.Align.CENTER
            val dayStr = String.format(Locale.US, "%02d", day.solarDay)
            canvas.drawText(dayStr, w / 2f, 102f * u, textPaint)

            textPaint.typeface = sansBold
            textPaint.color = theme.ink
            textPaint.textSize = 12f * u
            canvas.drawText(day.weekday, w / 2f, 126f * u, textPaint)

            // Row 3: 2-column Lunar / Can Chi grid
            val row3Top = 140f * u
            val row3Bottom = 212f * u
            paint.color = theme.rule
            canvas.drawRect(padX, row3Top, w - padX, row3Top + stroke, paint)
            canvas.drawRect(padX, row3Bottom, w - padX, row3Bottom + stroke, paint)

            val divX = padX + 74f * u
            canvas.drawRect(divX, row3Top + 10f * u, divX + stroke, row3Bottom - 10f * u, paint)

            // Left column: lunar day
            val leftCenter = padX + 34f * u
            textPaint.typeface = serifBold
            textPaint.color = theme.ink
            textPaint.textSize = 28f * u
            textPaint.textAlign = Paint.Align.CENTER
            val lunarStr = if (day.lunarDay > 0) "${day.lunarDay}" else "--"
            canvas.drawText(lunarStr, leftCenter, row3Top + 37f * u, textPaint)

            textPaint.typeface = sansRegular
            textPaint.color = theme.inkMuted
            textPaint.textSize = 10.5f * u
            val lunarSub = if (day.lunarMonth > 0) day.lunarMonthLabel else "Âm lịch"
            canvas.drawText(lunarSub, leftCenter, row3Top + 55f * u, textPaint)

            // Right column: Can Chi & Hoàng Đạo / lễ
            val rightMaxW = (w - padX) - (divX + 9f * u)
            textPaint.textAlign = Paint.Align.RIGHT
            textPaint.textSize = 11.2f * u
            if (day.canChiDay.isNotEmpty()) {
                textPaint.typeface = sansRegular
                textPaint.color = theme.ink
                val t = TextUtils.ellipsize("Ngày ${day.canChiDay}", textPaint, rightMaxW, TextUtils.TruncateAt.END).toString()
                canvas.drawText(t, w - padX, row3Top + 25f * u, textPaint)
            }
            if (day.canChiYear.isNotEmpty()) {
                textPaint.typeface = sansRegular
                textPaint.color = theme.inkMuted
                val t = TextUtils.ellipsize("Năm ${day.canChiYear}", textPaint, rightMaxW, TextUtils.TruncateAt.END).toString()
                canvas.drawText(t, w - padX, row3Top + 41f * u, textPaint)
            }
            if (day.dayBadge.isNotEmpty()) {
                textPaint.typeface = sansBold
                textPaint.color = if (day.isAuspicious) theme.auspicious else theme.inkMuted
                val t = TextUtils.ellipsize(day.dayBadge, textPaint, rightMaxW, TextUtils.TruncateAt.END).toString()
                canvas.drawText(t, w - padX, row3Top + 57f * u, textPaint)
            }

            // Row 4: Upcoming Event footer
            val footerY = 230f * u
            textPaint.textSize = 11.2f * u
            textPaint.typeface = sansRegular
            textPaint.color = theme.inkMuted
            textPaint.textAlign = Paint.Align.RIGHT
            val metaW = if (day.eventMeta.isNotEmpty()) {
                val mw = textPaint.measureText(day.eventMeta)
                canvas.drawText(day.eventMeta, w - padX, footerY, textPaint)
                mw + 8f * u
            } else {
                0f
            }

            textPaint.typeface = sansBold
            textPaint.color = theme.ink
            textPaint.textAlign = Paint.Align.LEFT
            val titleMaxW = max(20f * u, innerW - metaW)
            val title = TextUtils.ellipsize(day.eventTitle, textPaint, titleMaxW, TextUtils.TruncateAt.END).toString()
            canvas.drawText(title, padX, footerY, textPaint)
        }

        private fun centerTextY(centerY: Float, tp: Paint): Float {
            val fm = tp.fontMetrics
            return centerY - (fm.descent + fm.ascent) / 2f
        }

        private fun flutterPose(ms: Float, w: Float, h: Float): FlutterPose {
            val cx = w / 2f
            val cy = h / 2f
            val k = (ms / TEAR_MS).coerceIn(0f, 1f)
            val a = 14f * (k * k + 0.04f * sin(k * PI.toFloat() * 4f) * (1f - k))
            val r = a * PI.toFloat() / 180f
            val hx = cos(r) * cx - sin(r) * cy - cx
            val hy = sin(r) * cx + cos(r) * cy - cy
            if (ms <= TEAR_MS) {
                return FlutterPose(hx, hy, 22f * k, a, 16f * k, -14f * k, 1f)
            }
            val t = (ms - TEAR_MS) / 1000f
            val w0 = (2.0 * PI / 0.82).toFloat()
            val ph = w0 * t
            val g = 1f - exp(-t / 0.28f)
            val v = 300f
            val tau = 0.2f
            return FlutterPose(
                x = hx - 64f * g * sin(ph) + 14f * t,
                y = hy + v * (t - tau * (1f - exp(-t / tau))) + g * 1.2f * v * sin(2f * ph) / (2f * w0),
                z = 22f + 110f * g,
                rz = a * exp(-t / 0.22f) - 24f * g * cos(ph + 0.45f),
                rx = 16f + 46f * (1f - exp(-t / 0.28f)) + 9f * g * sin(2f * ph),
                ry = -14f * exp(-t / 0.3f) + 22f * g * sin(ph),
                op = ((FALL_MS / 1000f - t) / 0.3f).coerceIn(0f, 1f)
            )
        }

        private fun computePaperPoint3D(
            out: PaperVertex,
            uFrac: Float,
            vFrac: Float,
            ms: Float,
            w: Float,
            h: Float,
            c: FlutterPose
        ) {
            val k = (ms / TEAR_MS).coerceIn(0f, 1f)
            val t = max(0f, (ms - TEAR_MS) / 1000f)
            val w0 = (2.0 * PI / 0.82).toFloat()
            val ph = w0 * t

            val wing = 2f * uFrac - 1f
            val chord = 2f * vFrac - 1f
            val peelEnv = sin(k * PI.toFloat() / 2f) * exp(-t / 0.36f)
            val aeroEnv = if (t > 0f) 1f - exp(-t / 0.22f) else 0f

            var lx = (uFrac - 0.5f) * w
            var ly = (vFrac - 0.5f) * h
            var lz = 0f

            // 1) Spanwise isometric U-camber
            val plunge = 0.70f + 0.36f * sin(2f * ph)
            val spanAlpha = peelEnv * 0.44f + aeroEnv * (0.58f * plunge)
            if (spanAlpha > 0.005f) {
                val ru = (w * 0.5f) / spanAlpha
                val th = wing * spanAlpha
                lx = ru * sin(th)
                lz += ru * (1f - cos(th)) - ru * (1f - cos(spanAlpha)) * 0.35f
            }

            // 2) Diagonal lower-right peel curl
            if (peelEnv > 0.003f) {
                val nx = 0.62f
                val ny = 0.785f
                val dist = (uFrac * w * nx + vFrac * h * ny) -
                    (w * nx + h * ny) * (0.84f - 0.50f * k.toDouble().pow(0.65).toFloat())
                if (dist > 0f) {
                    val rad = 76f / max(0.28f, peelEnv)
                    val th = min(1.42f, dist / rad)
                    val delta = rad * sin(th) - dist
                    lx += delta * nx
                    ly += delta * ny
                    lz += rad * (1f - cos(th))
                }
            }

            // 3) Top-right detached lip curl & droop
            val ripProgress = k + 0.04f * sin(k * PI.toFloat() * 4f) * (1f - k)
            val ripFront = 1f - ripProgress.coerceIn(0f, 1f)
            if (peelEnv > 0.003f) {
                val uFree = max(0f, (uFrac - ripFront * 0.85f) / max(0.18f, 1f - ripFront * 0.85f))
                val topFlap = (1f - vFrac).toDouble().pow(1.8).toFloat() *
                    min(1f, uFree).toDouble().pow(1.25).toFloat()
                val flapAngle = peelEnv * 0.90f * topFlap
                ly += 38f * (1f - cos(flapAngle))
                lz += 38f * sin(flapAngle)
            }

            // 4) Chordwise C-flex & torsional ripple
            val chordBeta = peelEnv * 0.28f + aeroEnv * (0.44f * cos(ph * 0.95f - 0.3f))
            if (abs(chordBeta) > 0.005f) {
                val rv = (h * 0.5f) / chordBeta
                val tv = chord * chordBeta
                ly = rv * sin(tv) + (ly - chord * h * 0.5f)
                lz += rv * (1f - cos(tv)) - rv * (1f - cos(chordBeta)) * 0.35f
            }
            val twistZ = peelEnv * 12f * wing * chord +
                aeroEnv * (17f * wing * chord * sin(ph + 0.6f) - 11f * cos(ph) * wing * wing * wing)
            lz += twistZ
            val wingSign = when {
                wing > 0f -> 1f
                wing < 0f -> -1f
                else -> 0f
            }
            lx -= wingSign * (twistZ * twistZ) / (3.0f * w)

            val deg = PI.toFloat() / 180f
            val ry = c.ry * deg
            val rx = c.rx * deg
            val rz = c.rz * deg
            val cosY = cos(ry); val sinY = sin(ry)
            val cosX = cos(rx); val sinX = sin(rx)
            val cosZ = cos(rz); val sinZ = sin(rz)

            val x1 = lx * cosY + lz * sinY
            val z1 = -lx * sinY + lz * cosY
            val y2 = ly * cosX - z1 * sinX
            val z2 = ly * sinX + z1 * cosX
            val x3 = x1 * cosZ - y2 * sinZ
            val y3 = x1 * sinZ + y2 * cosZ

            var wx = w / 2f + c.x + x3
            var wy = h / 2f + c.y + y3
            var wz = c.z + z2

            if (ms < TEAR_MS) {
                val releaseFade = 1f - k * k * k
                if (uFrac <= ripFront + 0.08f) {
                    val uFactor = ((ripFront + 0.08f - uFrac) / 0.16f).coerceIn(0f, 1f)
                    val pin = (1f - vFrac).toDouble().pow(2.3).toFloat() * uFactor * releaseFade
                    wx = wx * (1f - pin) + (uFrac * w) * pin
                    wy = wy * (1f - pin) + (vFrac * h) * pin
                    wz = wz * (1f - pin)
                }
                wz = max(0f, wz)
            }

            val proj = FOCAL / max(200f, FOCAL - wz)
            out.wx = wx
            out.wy = wy
            out.wz = wz
            out.sx = w / 2f + (wx - w / 2f) * proj
            out.sy = h / 2f + (wy - h / 2f) * proj
        }

        private fun drawTearMesh(
            canvas: Canvas,
            ms: Float,
            offsetX: Float,
            offsetY: Float,
            u: Float,
            canonH: Float
        ) {
            val frontBmp = tearFrontBitmap ?: return
            if (tearBackBitmap == null) return
            val frontSh = tearFrontShader ?: return
            val backSh = tearBackShader ?: return

            val c = flutterPose(ms, CANON_CARD_W, canonH)
            if (c.op <= 0.005f) return

            var sumZ = 0f
            for (j in 0..MESH_NY) {
                val vf = j.toFloat() / MESH_NY
                for (i in 0..MESH_NX) {
                    val p = grid[j][i]
                    computePaperPoint3D(p, i.toFloat() / MESH_NX, vf, ms, CANON_CARD_W, canonH, c)
                    sumZ += p.wz
                }
            }
            val avgZ = sumZ / ((MESH_NX + 1) * (MESH_NY + 1))

            // 1) Curved blurred wall shadow
            val shAlpha = (0.26f * (1f - avgZ / 155f).coerceIn(0f, 1f) * c.op * 255f).toInt()
            if (shAlpha > 2) {
                val path = Path()
                fun moveOrLine(p: PaperVertex, first: Boolean) {
                    val px = offsetX + (p.wx + p.wz * 0.22f) * u
                    val py = offsetY + (p.wy + p.wz * 0.44f) * u
                    if (first) path.moveTo(px, py) else path.lineTo(px, py)
                }
                for (i in 0..MESH_NX) moveOrLine(grid[0][i], i == 0)
                for (j in 1..MESH_NY) moveOrLine(grid[j][MESH_NX], false)
                for (i in MESH_NX - 1 downTo 0) moveOrLine(grid[MESH_NY][i], false)
                for (j in MESH_NY - 1 downTo 1) moveOrLine(grid[j][0], false)
                path.close()
                shadowPaint.style = Paint.Style.FILL
                shadowPaint.color = Color.argb(shAlpha, 0, 0, 0)
                shadowPaint.maskFilter = BlurMaskFilter((2.5f + avgZ * 0.14f) * u, BlurMaskFilter.Blur.NORMAL)
                canvas.drawPath(path, shadowPaint)
                shadowPaint.maskFilter = null
            }

            // 2) Sort triangles back-to-front
            triList.clear()
            val tw = frontBmp.width.toFloat()
            val th = frontBmp.height.toFloat()
            for (j in 0 until MESH_NY) {
                val v0 = (j.toFloat() / MESH_NY) * th
                val v1 = ((j + 1).toFloat() / MESH_NY) * th
                for (i in 0 until MESH_NX) {
                    val u0 = (i.toFloat() / MESH_NX) * tw
                    val u1 = ((i + 1).toFloat() / MESH_NX) * tw
                    val p00 = grid[j][i]
                    val p10 = grid[j][i + 1]
                    val p01 = grid[j + 1][i]
                    val p11 = grid[j + 1][i + 1]
                    triList.add(TriItem(p00, p10, p11, u0, v0, u1, v0, u1, v1, (p00.wz + p10.wz + p11.wz) / 3f))
                    triList.add(TriItem(p00, p11, p01, u0, v0, u1, v1, u0, v1, (p00.wz + p11.wz + p01.wz) / 3f))
                }
            }
            triList.sortBy { it.z }

            val maxVerts = triList.size * 3
            val verts = FloatArray(maxVerts * 2)
            val texs = FloatArray(maxVerts * 2)
            val shadeVerts = FloatArray(maxVerts * 2)
            val shadeCols = IntArray(maxVerts)
            var shadeCount = 0

            val lx = -0.36f
            val ly = -0.50f
            val lz = 0.79f
            val expand = 0.55f * u
            val baseAlpha = (c.op * 255f).toInt().coerceIn(0, 255)

            var runBack = false
            var runStart = true
            var count = 0

            fun flushRun() {
                if (count == 0) return
                shaderPaint.shader = if (runBack) backSh else frontSh
                shaderPaint.alpha = baseAlpha
                canvas.drawVertices(
                    Canvas.VertexMode.TRIANGLES,
                    count * 2,
                    verts, 0,
                    texs, 0,
                    null, 0,
                    null, 0, 0,
                    shaderPaint
                )
                count = 0
            }

            fun writeExpanded(idx: Int, x: Float, y: Float, cx: Float, cy: Float) {
                val dx = x - cx
                val dy = y - cy
                val d = sqrt(dx * dx + dy * dy)
                if (d > 1e-4f) {
                    verts[idx] = x + (dx / d) * expand
                    verts[idx + 1] = y + (dy / d) * expand
                } else {
                    verts[idx] = x
                    verts[idx + 1] = y
                }
            }

            for (t in triList) {
                val x0 = offsetX + t.p0.sx * u
                val y0 = offsetY + t.p0.sy * u
                val x1 = offsetX + t.p1.sx * u
                val y1 = offsetY + t.p1.sy * u
                val x2 = offsetX + t.p2.sx * u
                val y2 = offsetY + t.p2.sy * u

                val cross2D = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0)
                if (abs(cross2D) < 0.2f) continue

                val isBack = cross2D < 0f
                if (runStart) {
                    runBack = isBack
                    runStart = false
                } else if (isBack != runBack) {
                    flushRun()
                    runBack = isBack
                }

                val cx = (x0 + x1 + x2) / 3f
                val cy = (y0 + y1 + y2) / 3f
                val vi = count * 2
                writeExpanded(vi, x0, y0, cx, cy)
                writeExpanded(vi + 2, x1, y1, cx, cy)
                writeExpanded(vi + 4, x2, y2, cx, cy)

                texs[vi] = t.u0; texs[vi + 1] = t.v0
                texs[vi + 2] = t.u1; texs[vi + 3] = t.v1
                texs[vi + 4] = t.u2; texs[vi + 5] = t.v2
                count += 3

                // Directional 3D normal lighting
                val ax = t.p1.wx - t.p0.wx; val ay = t.p1.wy - t.p0.wy; val az = t.p1.wz - t.p0.wz
                val bx = t.p2.wx - t.p0.wx; val by = t.p2.wy - t.p0.wy; val bz = t.p2.wz - t.p0.wz
                var nx = ay * bz - az * by
                var ny = az * bx - ax * bz
                var nz = ax * by - ay * bx
                val nLen = sqrt(nx * nx + ny * ny + nz * nz)
                if (nLen > 1e-4f) {
                    val sign = if (isBack) 1f else -1f
                    nx = (nx / nLen) * sign
                    ny = (ny / nLen) * sign
                    nz = (nz / nLen) * sign
                } else {
                    nx = 0f; ny = 0f; nz = 1f
                }

                val shade = ((nx * lx + ny * ly + nz * lz) - 0.62f) * 0.42f
                if (abs(shade) > 0.01f) {
                    val col = if (shade > 0f) {
                        Color.argb((min(0.28f, shade) * c.op * 255f).toInt(), 255, 255, 255)
                    } else {
                        Color.argb((min(0.24f, -shade) * c.op * 255f).toInt(), 28, 20, 14)
                    }
                    val si = shadeCount * 2
                    shadeVerts[si] = verts[vi]; shadeVerts[si + 1] = verts[vi + 1]
                    shadeVerts[si + 2] = verts[vi + 2]; shadeVerts[si + 3] = verts[vi + 3]
                    shadeVerts[si + 4] = verts[vi + 4]; shadeVerts[si + 5] = verts[vi + 5]
                    shadeCols[shadeCount] = col
                    shadeCols[shadeCount + 1] = col
                    shadeCols[shadeCount + 2] = col
                    shadeCount += 3
                }
            }
            flushRun()

            if (shadeCount > 0) {
                canvas.drawVertices(
                    Canvas.VertexMode.TRIANGLES,
                    shadeCount * 2,
                    shadeVerts, 0,
                    null, 0,
                    shadeCols, 0,
                    null, 0, 0,
                    colorVertPaint
                )
            }
        }
    }
}
