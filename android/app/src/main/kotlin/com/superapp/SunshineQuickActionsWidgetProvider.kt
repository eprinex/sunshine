package com.superapp

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * Resizable home-screen quick actions widget.
 *
 * - Small (2x1): Takıma gir · Ölçüm · Notlar
 * - Medium (4x2): + Arkadaşlar · Oyunlar
 * - Large (4x3): + Sohbetler · Ana sayfa
 *
 * Clicks must use [HomeWidgetLaunchIntent] so Flutter receives the URI via
 * [HomeWidget.initiallyLaunchedFromHomeWidget] / [HomeWidget.widgetClicked].
 */
class SunshineQuickActionsWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, id)
        }
    }

    companion object {
        private fun prefs(context: Context): SharedPreferences =
            HomeWidgetPlugin.getData(context)

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
            val layout = when {
                minWidth >= 250 && minHeight >= 180 -> R.layout.sunshine_widget_large
                minWidth >= 180 -> R.layout.sunshine_widget_medium
                else -> R.layout.sunshine_widget_small
            }

            val data = prefs(context)
            val views = RemoteViews(context.packageName, layout)

            views.setTextViewText(
                R.id.widget_title,
                data.getString("title", "Sunshine") ?: "Sunshine",
            )
            views.setTextViewText(
                R.id.btn_team_label,
                data.getString("team_label", "Takıma gir") ?: "Takıma gir",
            )
            views.setTextViewText(
                R.id.btn_measure_label,
                data.getString("measure_label", "Ölçüm") ?: "Ölçüm",
            )
            views.setTextViewText(
                R.id.btn_notes_label,
                data.getString("notes_label", "Notlar") ?: "Notlar",
            )

            bindAction(context, views, R.id.btn_team, "sunshine://team")
            bindAction(context, views, R.id.btn_measure, "sunshine://measure")
            bindAction(context, views, R.id.btn_notes, "sunshine://notes")

            // Optional larger-size buttons (may be absent on small layout).
            trySetText(views, R.id.btn_friends_label, data.getString("friends_label", "Arkadaşlar"))
            trySetText(views, R.id.btn_games_label, data.getString("games_label", "Oyunlar"))
            trySetText(views, R.id.btn_chat_label, data.getString("chat_label", "Sohbetler"))
            bindActionOptional(context, views, R.id.btn_friends, "sunshine://friends")
            bindActionOptional(context, views, R.id.btn_games, "sunshine://games")
            bindActionOptional(context, views, R.id.btn_chat, "sunshine://chat")
            bindActionOptional(context, views, R.id.btn_home, "sunshine://home")

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun trySetText(views: RemoteViews, id: Int, text: String?) {
            try {
                views.setTextViewText(id, text ?: "")
                views.setViewVisibility(id, View.VISIBLE)
            } catch (_: Exception) {
            }
        }

        private fun bindAction(
            context: Context,
            views: RemoteViews,
            viewId: Int,
            uri: String,
        ) {
            // HomeWidgetLaunchIntent always uses requestCode 0, which can collide
            // across buttons. Keep the plugin's LAUNCH action (required for Flutter
            // to receive the URI) but give each button a unique request code.
            val intent = android.content.Intent(context, MainActivity::class.java).apply {
                data = Uri.parse(uri)
                action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
            }
            val flags = android.app.PendingIntent.FLAG_UPDATE_CURRENT or
                android.app.PendingIntent.FLAG_IMMUTABLE
            val pending = android.app.PendingIntent.getActivity(
                context,
                uri.hashCode(),
                intent,
                flags,
            )
            views.setOnClickPendingIntent(viewId, pending)
        }

        private fun bindActionOptional(
            context: Context,
            views: RemoteViews,
            viewId: Int,
            uri: String,
        ) {
            try {
                bindAction(context, views, viewId, uri)
            } catch (_: Exception) {
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle?,
    ) {
        updateAppWidget(context, appWidgetManager, appWidgetId)
    }
}
