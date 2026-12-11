package com.hitman47.pcwake

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import android.widget.EditText
import android.widget.Toast
import org.json.JSONObject

class SettingsActivity : Activity() {
    private lateinit var macInput: EditText
    private lateinit var broadcastInput: EditText
    private lateinit var portInput: EditText

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_settings)

        macInput = findViewById(R.id.mac_input)
        broadcastInput = findViewById(R.id.broadcast_input)
        portInput = findViewById(R.id.port_input)

        val config = WakePreferences.load(this)
        macInput.setText(config.macAddress)
        broadcastInput.setText(config.broadcastAddress)
        portInput.setText(config.udpPort.toString())

        findViewById<Button>(R.id.import_config_button).setOnClickListener { openConfigFile() }
        findViewById<Button>(R.id.save_button).setOnClickListener { saveConfiguration() }
        findViewById<Button>(R.id.cancel_button).setOnClickListener { finish() }
    }


    private fun openConfigFile() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivityForResult(intent, REQUEST_IMPORT_CONFIG)
    }

    @Deprecated("Uses the platform document picker for compatibility without extra libraries.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_IMPORT_CONFIG || resultCode != RESULT_OK) return

        val uri = data?.data ?: return
        try {
            val jsonText = contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use {
                it.readText()
            } ?: throw IllegalArgumentException("Le fichier n’a pas pu être lu.")
            val json = JSONObject(jsonText)
            val schemaVersion = json.optInt("schemaVersion", 1)
            require(schemaVersion == 1) { "Version de fichier non prise en charge : $schemaVersion." }

            val importedConfig = WakeConfig(
                macAddress = json.getString("macAddress"),
                broadcastAddress = json.getString("broadcastAddress"),
                udpPort = json.getInt("udpPort")
            ).validated()

            WakePreferences.save(this, importedConfig)
            macInput.setText(importedConfig.macAddress)
            broadcastInput.setText(importedConfig.broadcastAddress)
            portInput.setText(importedConfig.udpPort.toString())
            WakePreferences.saveWidgetStatus(this, getString(R.string.widget_caption))
            WakePreferences.saveLastMessage(this, getString(R.string.ready_status))
            WidgetRenderer.updateAll(this)
            Toast.makeText(this, R.string.import_config_success, Toast.LENGTH_LONG).show()
        } catch (exception: Exception) {
            Toast.makeText(
                this,
                getString(R.string.import_config_error, exception.localizedMessage ?: exception.javaClass.simpleName),
                Toast.LENGTH_LONG
            ).show()
        }
    }

    companion object {
        private const val REQUEST_IMPORT_CONFIG = 4101
    }

    private fun saveConfiguration() {
        val port = portInput.text.toString().trim().toIntOrNull()
        if (port == null) {
            portInput.error = getString(R.string.invalid_port)
            return
        }

        try {
            val config = WakeConfig(
                macAddress = macInput.text.toString(),
                broadcastAddress = broadcastInput.text.toString(),
                udpPort = port
            ).validated()

            WakePreferences.save(this, config)
            WakePreferences.saveWidgetStatus(this, getString(R.string.widget_caption))
            WakePreferences.saveLastMessage(this, getString(R.string.ready_status))
            WidgetRenderer.updateAll(this)
            Toast.makeText(this, R.string.settings_saved, Toast.LENGTH_SHORT).show()
            finish()
        } catch (exception: IllegalArgumentException) {
            Toast.makeText(
                this,
                exception.localizedMessage ?: getString(R.string.invalid_configuration),
                Toast.LENGTH_LONG
            ).show()
        }
    }
}
