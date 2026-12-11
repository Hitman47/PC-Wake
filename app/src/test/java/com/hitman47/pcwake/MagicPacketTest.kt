package com.hitman47.pcwake

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MagicPacketTest {
    @Test
    fun createsTheStandard102BytePacket() {
        val packet = MagicPacket.create("AA-BB-CC-DD-EE-FF")

        assertEquals(102, packet.size)
        assertArrayEquals(ByteArray(6) { 0xFF.toByte() }, packet.copyOfRange(0, 6))
    }

    @Test
    fun repeatsTheMacExactly16Times() {
        val mac = byteArrayOf(0xAA.toByte(), 0xBB.toByte(), 0xCC.toByte(), 0xDD.toByte(), 0xEE.toByte(), 0xFF.toByte())
        val packet = MagicPacket.create("AA-BB-CC-DD-EE-FF")

        repeat(16) { repetition ->
            val start = 6 + repetition * 6
            assertArrayEquals(mac, packet.copyOfRange(start, start + 6))
        }
    }

    @Test
    fun acceptsColonAndDotSeparators() {
        val hyphenated = MagicPacket.create("AA-BB-CC-DD-EE-FF")
        val colonSeparated = MagicPacket.create("AA:BB:CC:DD:EE:FF")
        val dotSeparated = MagicPacket.create("AABB.CCDD.EEFF")

        assertArrayEquals(hyphenated, colonSeparated)
        assertArrayEquals(hyphenated, dotSeparated)
    }

    @Test
    fun rejectsMalformedMacAddresses() {
        val invalidAddresses = listOf(
            "AA-BB-CC-DD-EE",
            "AA-BB-CC-DD-EE-7Z",
            "not-a-mac",
            ""
        )

        invalidAddresses.forEach { address ->
            var rejected = false
            try {
                MagicPacket.create(address)
            } catch (_: IllegalArgumentException) {
                rejected = true
            }
            assertTrue("Expected MAC to be rejected: $address", rejected)
        }
    }
}
