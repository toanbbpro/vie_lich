package com.toanbb.vie_lich

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

class HomeScreenWidgetProvider4x2 : HomeScreenWidgetProvider() {

    override val imageFileName: String get() = "home_widget/widget_image_4x2.png"
    override val layoutResId: Int get() = R.layout.widget_layout_4x2
    override val imageViewId: Int get() = R.id.widget_image_4x2
    override val reqWidth: Int get() = 800
    override val reqHeight: Int get() = 360
    override val logTag: String get() = "WidgetDebug4x2"

    override fun bindClickActions(context: Context, views: RemoteViews) {
        views.setOnClickPendingIntent(R.id.left_click_area, openTabIntent(context, 1, "day"))
        views.setOnClickPendingIntent(R.id.right_click_area, openTabIntent(context, 2, "month"))
    }

    private fun openTabIntent(context: Context, requestCode: Int, tab: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            data = Uri.parse("vielich://open?tab=$tab")
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            // Dùng FLAG_CANCEL_CURRENT để xóa cache cũ
            PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
