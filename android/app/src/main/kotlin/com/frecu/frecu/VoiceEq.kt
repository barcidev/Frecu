package com.frecu.frecu

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sign
import kotlin.math.sin
import kotlin.math.tanh

/**
 * Ecualización de la voz que sale del micrófono, después del procesado de
 * WebRTC: un corte suave de la caja en los graves medios, un realce de la
 * presencia de las consonantes y un limitador suave para que el realce no
 * sature. Las muestras vienen en coma flotante a escala de 16 bits
 * (±[FULL_SCALE]), así que el umbral y el techo están en esa escala.
 */
internal class VoiceEq(sampleRate: Double) {
    private val bands = arrayOf(
        Biquad.peaking(BOX_HZ, sampleRate, BOX_Q, BOX_DB),
        Biquad.peaking(PRESENCE_HZ, sampleRate, PRESENCE_Q, PRESENCE_DB),
    )

    /** Coeficientes de la envolvente de pico por muestra. */
    private val attack = exp(-1.0 / (ATTACK_S * sampleRate))
    private val release = exp(-1.0 / (RELEASE_S * sampleRate))
    private var envelope = 0.0

    /** Ecualiza y limita una muestra. */
    fun next(x: Double): Double {
        var y = x
        for (band in bands) y = band.next(y)
        return limit(y)
    }

    /**
     * Limitador suave: la ganancia baja a `umbral / envolvente` por encima
     * del umbral, y lo que aún lo pase antes de que baje se dobla con `tanh`
     * hacia el techo, sin llegar nunca a él ni recortar en duro.
     */
    private fun limit(y: Double): Double {
        val level = abs(y)
        val coeff = if (level > envelope) attack else release
        envelope = coeff * envelope + (1 - coeff) * level
        val gain = if (envelope > THRESHOLD) THRESHOLD / envelope else 1.0
        val z = y * gain
        val over = abs(z) - THRESHOLD
        if (over <= 0) return z
        val room = CEILING - THRESHOLD
        return sign(z) * (THRESHOLD + room * tanh(over / room))
    }

    private companion object {
        const val FULL_SCALE = 32768.0
        const val BOX_HZ = 300.0
        const val BOX_Q = 1.0
        const val BOX_DB = -2.5
        const val PRESENCE_HZ = 3000.0
        const val PRESENCE_Q = 0.9
        const val PRESENCE_DB = 3.5
        const val ATTACK_S = 0.001
        const val RELEASE_S = 0.080

        /** −3 dBFS. */
        val THRESHOLD = FULL_SCALE * 10.0.pow(-3.0 / 20)

        /** −0,3 dBFS. */
        val CEILING = FULL_SCALE * 10.0.pow(-0.3 / 20)
    }
}

/** Sección de segundo orden (forma directa I) del recetario de RBJ. */
internal class Biquad private constructor(
    private val b0: Double,
    private val b1: Double,
    private val b2: Double,
    private val a1: Double,
    private val a2: Double,
    /** Falso si la frecuencia no cabe bajo Nyquist: entonces deja pasar. */
    private val valid: Boolean = true,
) {
    private var x1 = 0.0
    private var x2 = 0.0
    private var y1 = 0.0
    private var y2 = 0.0

    fun next(x: Double): Double {
        if (!valid) return x
        val y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1
        x1 = x
        y2 = y1
        y1 = y
        return y
    }

    companion object {
        private val passThrough get() = Biquad(1.0, 0.0, 0.0, 0.0, 0.0, valid = false)

        fun highPass(cutoff: Double, sampleRate: Double, q: Double): Biquad {
            if (cutoff <= 0 || cutoff >= sampleRate / 2) return passThrough
            val w0 = 2 * PI * cutoff / sampleRate
            val alpha = sin(w0) / (2 * q)
            val c = cos(w0)
            val a0 = 1 + alpha
            return Biquad(
                b0 = (1 + c) / 2 / a0,
                b1 = -(1 + c) / a0,
                b2 = (1 + c) / 2 / a0,
                a1 = -2 * c / a0,
                a2 = (1 - alpha) / a0,
            )
        }

        /** Campana de [gainDb] centrada en [freq]. */
        fun peaking(freq: Double, sampleRate: Double, q: Double, gainDb: Double): Biquad {
            if (freq <= 0 || freq >= sampleRate / 2) return passThrough
            val a = 10.0.pow(gainDb / 40)
            val w0 = 2 * PI * freq / sampleRate
            val alpha = sin(w0) / (2 * q)
            val c = cos(w0)
            val a0 = 1 + alpha / a
            return Biquad(
                b0 = (1 + alpha * a) / a0,
                b1 = -2 * c / a0,
                b2 = (1 - alpha * a) / a0,
                a1 = -2 * c / a0,
                a2 = (1 - alpha / a) / a0,
            )
        }
    }
}
