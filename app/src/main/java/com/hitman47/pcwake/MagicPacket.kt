package com.hitman47.pcwake

/** Builds the standard 102-byte Wake-on-LAN Magic Packet. */
object MagicPacket {
    const val PACKET_SIZE = 102
    const val MAC_REPEAT_COUNT = 16

    fun create(macAddress: String): ByteArray {
        val normalized = macAddress.trim().replace(Regex("[-:.]"), "")
        require(normalized.matches(Regex("(?i)[0-9a-f]{12}"))) {
            "Adresse MAC invalide. Exemple : AA-BB-CC-DD-EE-FF."
        }

        val macBytes = ByteArray(6) { index ->
            normalized.substring(index * 2, index * 2 + 2).toInt(16).toByte()
        }

        val packet = ByteArray(PACKET_SIZE)
        packet.fill(0xFF.toByte(), 0, 6)
        repeat(MAC_REPEAT_COUNT) { repetition ->
            System.arraycopy(macBytes, 0, packet, 6 + repetition * 6, macBytes.size)
        }
        return packet
    }
}
