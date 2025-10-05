package com.example.laporan_app.utils

import android.widget.ImageView
import coil.load
import okhttp3.OkHttpClient
import okhttp3.Request

object ApiClient {
    private val client = OkHttpClient()

    fun captureFromServer(imageView: ImageView) {
        val request = Request.Builder()
            .url("http://10.0.2.2:8000/capture") // kalau emulator, 10.0.2.2; kalau device real, pakai IP PC
            .build()

        Thread {
            client.newCall(request).execute().use { response ->
                if (response.isSuccessful) {
                    val bytes = response.body?.bytes()
                    if (bytes != null) {
                        imageView.post {
                            imageView.load(bytes)
                        }
                    }
                }
            }
        }.start()
    }
}
