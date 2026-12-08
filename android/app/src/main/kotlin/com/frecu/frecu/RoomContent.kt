package com.frecu.frecu

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log

/**
 * Lo que muestra la frecu, tal como lo manda la app. [art] compara por
 * instancia (`Bitmap` no redefine `equals`): la misma carátula es la misma.
 */
internal data class RoomContent(
    val title: String,
    val subtitle: String,
    val note: String?,
    val accent: Int,
    val art: Bitmap?,
    val buttons: List<RoomButton>,
    val tapInvites: Boolean,
) {
    companion object {
        private const val SIGNAL = 0xFFC4E05C.toInt()

        val empty = RoomContent("Frecu", "", null, SIGNAL, null, emptyList(), false)

        private val icons = mapOf(
            "mic" to R.drawable.ic_nt_mic,
            "micOff" to R.drawable.ic_nt_mic_off,
            "stop" to R.drawable.ic_nt_stop,
            "speaker" to R.drawable.ic_nt_speaker,
            "earpiece" to R.drawable.ic_nt_earpiece,
            "headset" to R.drawable.ic_nt_headset,
            "exit" to R.drawable.ic_nt_exit,
            "check" to R.drawable.ic_nt_check,
            "close" to R.drawable.ic_nt_close,
        )

        /** Decodifica la carátula en PNG; lento, fuera del hilo principal. */
        fun decode(bytes: ByteArray): Bitmap? = try {
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        } catch (e: Exception) {
            Log.w("FrecuRoomService", "Bad artwork", e)
            null
        }

        /** Lee el contenido de la app, con [art] ya decodificada. */
        fun from(map: Map<*, *>?, art: Bitmap?): RoomContent {
            if (map == null) return empty
            val buttons = (map["buttons"] as? List<*>).orEmpty().mapNotNull { raw ->
                val button = raw as? Map<*, *> ?: return@mapNotNull null
                val id = button["id"] as? String ?: return@mapNotNull null
                RoomButton(
                    id = id,
                    label = button["label"] as? String ?: id,
                    icon = icons[button["icon"] as? String] ?: R.drawable.ic_stat_frecu,
                )
            }
            return RoomContent(
                title = map["title"] as? String ?: "Frecu",
                subtitle = map["subtitle"] as? String ?: "",
                note = map["note"] as? String,
                accent = (map["accent"] as? Number)?.toInt() ?: SIGNAL,
                art = art,
                buttons = buttons,
                tapInvites = map["tapInvites"] == true,
            )
        }
    }
}
