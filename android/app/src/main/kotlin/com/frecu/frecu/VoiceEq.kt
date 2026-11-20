package com.frecu.frecu

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sign
import kotlin.math.sin
import kotlin.math.sqrt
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

    private val limiter = SoftLimiter(sampleRate, FULL_SCALE, THRESHOLD_DB, CEILING_DB)

    /** Ecualiza y limita una muestra. */
    fun next(x: Double): Double {
        var y = x
        for (band in bands) y = band.next(y)
        return limiter.fold(y * limiter.gain(abs(y)))
    }

    private companion object {
        const val FULL_SCALE = 32768.0
        const val BOX_HZ = 300.0
        const val BOX_Q = 1.0
        const val BOX_DB = -2.5
        const val PRESENCE_HZ = 3000.0
        const val PRESENCE_Q = 0.9
        const val PRESENCE_DB = 3.5
        const val THRESHOLD_DB = -3.0
        const val CEILING_DB = -0.3
    }
}

/**
 * Limitador suave de pico: la ganancia baja a `umbral / envolvente` por
 * encima del umbral ([gain], ataque 1 ms y liberación 80 ms), y lo que aún lo
 * pase antes de que baje se dobla con `tanh` hacia el techo ([fold]), sin
 * llegar nunca a él ni recortar en duro. Umbral y techo en dBFS respecto a
 * [fullScale].
 */
internal class SoftLimiter(
    sampleRate: Double,
    fullScale: Double,
    thresholdDb: Double,
    ceilingDb: Double,
) {
    private val threshold = fullScale * 10.0.pow(thresholdDb / 20)
    private val room = fullScale * 10.0.pow(ceilingDb / 20) - threshold

    /** Coeficientes de la envolvente de pico por muestra. */
    private val attack = exp(-1.0 / (ATTACK_S * sampleRate))
    private val release = exp(-1.0 / (RELEASE_S * sampleRate))
    private var envelope = 0.0

    /** Sigue el pico [level] (positivo) y da la ganancia de esta muestra. */
    fun gain(level: Double): Double {
        val coeff = if (level > envelope) attack else release
        envelope = coeff * envelope + (1 - coeff) * level
        return if (envelope > threshold) threshold / envelope else 1.0
    }

    /** Dobla con `tanh` hacia el techo lo que pase el umbral. */
    fun fold(z: Double): Double {
        val over = abs(z) - threshold
        if (over <= 0) return z
        return sign(z) * (threshold + room * tanh(over / room))
    }

    private companion object {
        const val ATTACK_S = 0.001
        const val RELEASE_S = 0.080
    }
}

/** Tipos de filtro del recetario de RBJ. */
internal enum class BiquadFilter { HIGH_PASS, LOW_PASS, LOW_SHELF, PEAKING, HIGH_SHELF }

/**
 * Sección de segundo orden (forma directa I) del recetario de RBJ. [tune]
 * cambia los coeficientes conservando el estado, para mover un filtro que ya
 * está sonando sin clics.
 */
internal class Biquad private constructor() {
    private var b0 = 1.0
    private var b1 = 0.0
    private var b2 = 0.0
    private var a1 = 0.0
    private var a2 = 0.0

    /** Falso si la frecuencia no cabe bajo Nyquist: entonces deja pasar. */
    private var valid = false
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

    /**
     * Recalcula los coeficientes para [filter] en [freq] con [q] y [gainDb]
     * (los pasos alto y bajo no usan la ganancia), sin tocar el estado.
     */
    fun tune(filter: BiquadFilter, freq: Double, sampleRate: Double, q: Double, gainDb: Double) {
        if (freq <= 0 || freq >= sampleRate / 2 || q <= 0) {
            valid = false
            return
        }
        val w0 = 2 * PI * freq / sampleRate
        val alpha = sin(w0) / (2 * q)
        val c = cos(w0)
        val a = 10.0.pow(gainDb / 40)
        val root = 2 * sqrt(a) * alpha
        when (filter) {
            BiquadFilter.HIGH_PASS -> set(
                (1 + c) / 2, -(1 + c), (1 + c) / 2,
                1 + alpha, -2 * c, 1 - alpha,
            )
            BiquadFilter.LOW_PASS -> set(
                (1 - c) / 2, 1 - c, (1 - c) / 2,
                1 + alpha, -2 * c, 1 - alpha,
            )
            BiquadFilter.PEAKING -> set(
                1 + alpha * a, -2 * c, 1 - alpha * a,
                1 + alpha / a, -2 * c, 1 - alpha / a,
            )
            BiquadFilter.LOW_SHELF -> set(
                a * ((a + 1) - (a - 1) * c + root),
                2 * a * ((a - 1) - (a + 1) * c),
                a * ((a + 1) - (a - 1) * c - root),
                (a + 1) + (a - 1) * c + root,
                -2 * ((a - 1) + (a + 1) * c),
                (a + 1) + (a - 1) * c - root,
            )
            BiquadFilter.HIGH_SHELF -> set(
                a * ((a + 1) + (a - 1) * c + root),
                -2 * a * ((a - 1) + (a + 1) * c),
                a * ((a + 1) + (a - 1) * c - root),
                (a + 1) - (a - 1) * c + root,
                2 * ((a - 1) - (a + 1) * c),
                (a + 1) - (a - 1) * c - root,
            )
        }
    }

    private fun set(nb0: Double, nb1: Double, nb2: Double, a0: Double, na1: Double, na2: Double) {
        b0 = nb0 / a0
        b1 = nb1 / a0
        b2 = nb2 / a0
        a1 = na1 / a0
        a2 = na2 / a0
        valid = true
    }

    companion object {
        /** Un filtro de tipo [filter] ya sintonizado. */
        fun of(filter: BiquadFilter, freq: Double, sampleRate: Double, q: Double, gainDb: Double) =
            Biquad().apply { tune(filter, freq, sampleRate, q, gainDb) }

        fun highPass(cutoff: Double, sampleRate: Double, q: Double) =
            of(BiquadFilter.HIGH_PASS, cutoff, sampleRate, q, 0.0)

        fun lowPass(cutoff: Double, sampleRate: Double, q: Double) =
            of(BiquadFilter.LOW_PASS, cutoff, sampleRate, q, 0.0)

        /** Campana de [gainDb] centrada en [freq]. */
        fun peaking(freq: Double, sampleRate: Double, q: Double, gainDb: Double) =
            of(BiquadFilter.PEAKING, freq, sampleRate, q, gainDb)

        /** Estante bajo de [gainDb] con su punto medio en [freq]. */
        fun lowShelf(freq: Double, sampleRate: Double, q: Double, gainDb: Double) =
            of(BiquadFilter.LOW_SHELF, freq, sampleRate, q, gainDb)

        /** Estante alto de [gainDb] con su punto medio en [freq]. */
        fun highShelf(freq: Double, sampleRate: Double, q: Double, gainDb: Double) =
            of(BiquadFilter.HIGH_SHELF, freq, sampleRate, q, gainDb)
    }
}
