package com.nittinchughani.airtrol

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class RemoteWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        draw(context)
    }
    companion object {
        fun refresh(context: Context, first: Pair<String, String>?) {
            context.getSharedPreferences("widget", Context.MODE_PRIVATE).edit()
                .putString("id", first?.first).putString("name", first?.second).apply()
            draw(context)
        }
        private fun draw(context: Context) {
            val prefs = context.getSharedPreferences("widget", Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.remote_widget)
            views.setTextViewText(R.id.remote_name, prefs.getString("name", "Open AirTrol"))
            val intent = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra("remote", prefs.getString("id", null))
            views.setOnClickPendingIntent(R.id.remote_name, PendingIntent.getActivity(context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            AppWidgetManager.getInstance(context).updateAppWidget(ComponentName(context, RemoteWidget::class.java), views)
        }
    }
}
