package com.hitman47.pcwake

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import java.net.DatagramPacket
import java.net.DatagramSocket

object WakeSender {
    const val PACKET_COUNT = 3
    const val INTERVAL_MS = 500L

    data class Result(
        val packetCount: Int,
        val bytesPerPacket: Int,
        val destination: String,
        val port: Int
    )

    /**
     * Sends on the tablet's Wi-Fi network, rather than a VPN network when one is active.
     * This keeps the Magic Packet on the tablet's Wi-Fi network when a VPN is also active.
     */
    fun send(context: Context, rawConfig: WakeConfig): Result {
        val config = rawConfig.validated()
        require(config.hasConfiguredTarget()) {
            "Aucune configuration personnelle : importe le fichier JSON ou saisis l’adresse MAC de ton PC."
        }
        val packetBytes = MagicPacket.create(config.macAddress)
        val destination = Ipv4Address.parse(config.broadcastAddress)
        val wifiNetwork = findWifiNetwork(context)
            ?: throw IllegalStateException(
                "Aucun réseau Wi-Fi actif n'a été trouvé. Connecte la tablette au Wi-Fi du réseau local du PC."
            )

        DatagramSocket(null).use { socket ->
            wifiNetwork.bindSocket(socket)
            socket.bind(null)
            socket.broadcast = true

            val datagram = DatagramPacket(
                packetBytes,
                packetBytes.size,
                destination,
                config.udpPort
            )

            repeat(PACKET_COUNT) { index ->
                socket.send(datagram)
                if (index < PACKET_COUNT - 1) {
                    Thread.sleep(INTERVAL_MS)
                }
            }
        }

        return Result(
            packetCount = PACKET_COUNT,
            bytesPerPacket = packetBytes.size,
            destination = destination.hostAddress ?: config.broadcastAddress,
            port = config.udpPort
        )
    }

    private fun findWifiNetwork(context: Context): Network? {
        val connectivityManager = context.getSystemService(ConnectivityManager::class.java)
            ?: return null

        val activeNetwork = connectivityManager.activeNetwork
        val activeCapabilities = activeNetwork?.let(connectivityManager::getNetworkCapabilities)
        if (activeNetwork != null && activeCapabilities?.hasTransport(
                NetworkCapabilities.TRANSPORT_WIFI
            ) == true
        ) {
            return activeNetwork
        }

        return connectivityManager.allNetworks.firstOrNull { network ->
            connectivityManager.getNetworkCapabilities(network)
                ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        }
    }
}
