package com.hitman47.pcwake

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Receives the widget tap without opening the main activity. */
class WakeWidgetCommandReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_SEND_WAKE) return

        val pendingResult = goAsync()
        Thread {
            try {
                WakePreferences.saveWidgetStatus(context, "ENVOI…")
                WakePreferences.saveLastMessage(context, "Envoi Wake-on-LAN déclenché depuis le widget…")
                WidgetRenderer.updateAll(context)

                WakeSender.send(context.applicationContext, WakePreferences.load(context))
                WakePreferences.saveWidgetStatus(context, "ENVOYÉ")
                WakePreferences.saveLastMessage(
                    context,
                    "3 paquets Wake-on-LAN de 102 octets envoyés. Cela confirme l'envoi, pas le démarrage du PC."
                )
            } catch (exception: Exception) {
                WakePreferences.saveWidgetStatus(context, "ERREUR")
                WakePreferences.saveLastMessage(
                    context,
                    "Échec de l'envoi Wake-on-LAN : ${exception.localizedMessage ?: exception.javaClass.simpleName}"
                )
            } finally {
                try {
                    WidgetRenderer.updateAll(context)
                } finally {
                    pendingResult.finish()
                }
            }
        }.start()
    }

    companion object {
        const val ACTION_SEND_WAKE = "com.hitman47.pcwake.action.SEND_WAKE"
    }
}
