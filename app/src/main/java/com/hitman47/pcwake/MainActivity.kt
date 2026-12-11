package com.hitman47.pcwake

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import android.widget.TextView
import java.util.concurrent.Executors

class MainActivity : Activity() {
    private val executor = Executors.newSingleThreadExecutor()
    private lateinit var wakeButton: Button
    private lateinit var statusText: TextView
    private lateinit var targetDetails: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        wakeButton = findViewById(R.id.wake_button)
        statusText = findViewById(R.id.status_text)
        targetDetails = findViewById(R.id.target_details)

        wakeButton.setOnClickListener { sendWakePacket() }
        findViewById<Button>(R.id.settings_button).setOnClickListener {
            startActivity(Intent(this, SettingsActivity::class.java))
        }

        refreshConfiguration()
        statusText.text = WakePreferences.lastMessage(this)
    }

    override fun onResume() {
        super.onResume()
        if (::targetDetails.isInitialized) {
            refreshConfiguration()
            statusText.text = WakePreferences.lastMessage(this)
        }
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }

    private fun refreshConfiguration() {
        val config = WakePreferences.load(this)
        targetDetails.text = getString(
            R.string.target_details,
            config.macAddress,
            config.broadcastAddress,
            config.udpPort
        )
    }

    private fun sendWakePacket() {
        wakeButton.isEnabled = false
        wakeButton.text = getString(R.string.sending_button)
        statusText.text = getString(R.string.sending_status)

        executor.execute {
            try {
                val result = WakeSender.send(applicationContext, WakePreferences.load(applicationContext))
                runOnUiThread {
                    val message = getString(
                        R.string.sent_status,
                        result.packetCount,
                        result.bytesPerPacket,
                        result.destination,
                        result.port
                    )
                    WakePreferences.saveLastMessage(this, message)
                    statusText.text = message
                    wakeButton.isEnabled = true
                    wakeButton.text = getString(R.string.wake_button)
                }
            } catch (exception: Exception) {
                runOnUiThread {
                    val message = getString(
                        R.string.error_status,
                        exception.localizedMessage ?: exception.javaClass.simpleName
                    )
                    WakePreferences.saveLastMessage(this, message)
                    statusText.text = message
                    wakeButton.isEnabled = true
                    wakeButton.text = getString(R.string.wake_button)
                }
            }
        }
    }
}
