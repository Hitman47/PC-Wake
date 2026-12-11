package com.hitman47.pcwake

import android.content.Context
import java.net.Inet4Address
import java.net.InetAddress

/** Public-safe defaults. Import the private JSON exported from the local PowerShell script. */
data class WakeConfig(
    val macAddress: String = DEFAULT_MAC_ADDRESS,
    val broadcastAddress: String = DEFAULT_BROADCAST_ADDRESS,
    val udpPort: Int = DEFAULT_UDP_PORT
) {
    fun validated(): WakeConfig {
        MagicPacket.create(macAddress)
        Ipv4Address.parse(broadcastAddress)
        require(udpPort in 1..65535) { "Le port UDP doit être compris entre 1 et 65535." }
        return copy(
            macAddress = macAddress.trim(),
            broadcastAddress = broadcastAddress.trim()
        )
    }

    fun hasConfiguredTarget(): Boolean {
        val normalizedMac = macAddress.replace(Regex("[-:.]"), "")
        return normalizedMac.any { it != '0' }
    }

    companion object {
        const val DEFAULT_MAC_ADDRESS = "00-00-00-00-00-00"
        const val DEFAULT_BROADCAST_ADDRESS = "255.255.255.255"
        const val DEFAULT_UDP_PORT = 9
    }
}

object Ipv4Address {
    fun parse(value: String): Inet4Address {
        val parts = value.trim().split('.')
        require(parts.size == 4) { "L'adresse de broadcast doit être une adresse IPv4 (ex. 10.0.0.255)." }

        val octets = parts.map { part ->
            require(part.isNotEmpty() && part.all { character -> character.isDigit() }) {
                "L'adresse de broadcast contient un octet invalide."
            }
            val number = part.toIntOrNull()
            require(number != null && number in 0..255) {
                "Chaque partie de l'adresse IPv4 doit être comprise entre 0 et 255."
            }
            number.toByte()
        }.toByteArray()

        return InetAddress.getByAddress(octets) as Inet4Address
    }
}

object WakePreferences {
    private const val PREFS_NAME = "pc_wake_preferences"
    private const val KEY_MAC = "target_mac"
    private const val KEY_BROADCAST = "broadcast_address"
    private const val KEY_PORT = "udp_port"
    private const val KEY_WIDGET_STATUS = "widget_status"
    private const val KEY_LAST_MESSAGE = "last_message"
    private const val DEFAULT_WIDGET_STATUS = "PC CIBLE"

    fun load(context: Context): WakeConfig {
        val preferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return WakeConfig(
            macAddress = preferences.getString(KEY_MAC, WakeConfig.DEFAULT_MAC_ADDRESS)
                ?: WakeConfig.DEFAULT_MAC_ADDRESS,
            broadcastAddress = preferences.getString(
                KEY_BROADCAST,
                WakeConfig.DEFAULT_BROADCAST_ADDRESS
            ) ?: WakeConfig.DEFAULT_BROADCAST_ADDRESS,
            udpPort = preferences.getInt(KEY_PORT, WakeConfig.DEFAULT_UDP_PORT)
        )
    }

    fun save(context: Context, config: WakeConfig) {
        val validated = config.validated()
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_MAC, validated.macAddress)
            .putString(KEY_BROADCAST, validated.broadcastAddress)
            .putInt(KEY_PORT, validated.udpPort)
            .apply()
    }

    fun saveLastMessage(context: Context, message: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LAST_MESSAGE, message)
            .apply()
    }

    fun lastMessage(context: Context): String {
        val preferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return preferences.getString(KEY_LAST_MESSAGE, null)
            ?: context.getString(
                if (load(context).hasConfiguredTarget()) R.string.ready_status
                else R.string.config_required_status
            )
    }

    fun saveWidgetStatus(context: Context, status: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_WIDGET_STATUS, status)
            .apply()
    }

    fun widgetStatus(context: Context): String {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_WIDGET_STATUS, DEFAULT_WIDGET_STATUS)
            ?: DEFAULT_WIDGET_STATUS
    }
}
