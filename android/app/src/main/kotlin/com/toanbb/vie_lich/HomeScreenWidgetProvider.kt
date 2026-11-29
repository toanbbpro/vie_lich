package com.toanbb.vie_lich

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import java.io.File

open class HomeScreenWidgetProvider : AppWidgetProvider() {

    protected open val imageFileName: String get() = "home_widget/widget_image.png"
    protected open val layoutResId: Int get() = R.layout.widget_layout
    protected open val imageViewId: Int get() = R.id.widget_image
    protected open val reqWidth: Int get() = 500
    protected open val reqHeight: Int get() = 375
    protected open val logTag: String get() = "WidgetDebug"

    protected open fun bindClickActions(context: Context, views: RemoteViews) {
        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        if (appWidgetIds.isEmpty()) return

        // Đường dẫn chuẩn của home_widget 0.10.0
        val imageFile = File(context.filesDir, imageFileName)

        if (!imageFile.exists() || imageFile.length() == 0L) {
            Log.e(logTag, "File ảnh không tồn tại ($imageFileName), bỏ qua update!")
            val views = RemoteViews(context.packageName, layoutResId)
            for (appWidgetId in appWidgetIds) {
                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
            return
        }

        val bitmap = decodeSampledBitmapFromFile(imageFile.absolutePath)
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, layoutResId).apply {
                if (bitmap != null) {
                    setImageViewBitmap(imageViewId, bitmap)
                }
                bindClickActions(context, this)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == AppWidgetManager.ACTION_APPWIDGET_UPDATE) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val componentName = ComponentName(context.packageName, javaClass.name)
            val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)
            if (appWidgetIds.isNotEmpty()) {
                onUpdate(context, appWidgetManager, appWidgetIds)
            }
        }
    }

    private fun decodeSampledBitmapFromFile(filePath: String): Bitmap? {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(filePath, options)
        options.inSampleSize = calculateInSampleSize(options)
        options.inJustDecodeBounds = false
        return BitmapFactory.decodeFile(filePath, options)
    }

    private fun calculateInSampleSize(options: BitmapFactory.Options): Int {
        val height = options.outHeight
        val width = options.outWidth
        var inSampleSize = 1

        if (height > reqHeight || width > reqWidth) {
            val halfHeight: Int = height / 2
            val halfWidth: Int = width / 2
            while ((halfHeight / inSampleSize) >= reqHeight && (halfWidth / inSampleSize) >= reqWidth) {
                inSampleSize *= 2
            }
        }
        return inSampleSize
    }
}
