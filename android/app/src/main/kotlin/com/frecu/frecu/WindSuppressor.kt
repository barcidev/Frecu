package com.frecu.frecu

import kotlin.math.ceil
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Supresor de viento de un solo micrófono, por tramos de 10 ms a escala de
 * 16 bits, después del procesado de WebRTC. Incluye el paso alto base
 * (Butterworth de 4.º orden a [BASE_HZ]).
 *
 * Hay voz si al menos [VOICE_MIN_FRAMES] de los últimos [VOICE_WINDOW_FRAMES]
 * tramos tienen tono (autocorrelación normalizada con pico ≥ [VOICED_CORR]
 * entre [PITCH_MIN_HZ] y [PITCH_MAX_HZ], medida en la banda de
 * [PITCH_LOW_HZ] a [PITCH_HIGH_HZ], donde los armónicos de la voz repiten su
 * periodo y el viento ya no domina), y dura [VOICE_HOLD_S]. Sin voz y sobre
 * [GATE_LEVEL_DB] la compuerta baja la ganancia hasta [MAX_ATT_DB]: después
 * de WebRTC el soplido casi no tiene graves, pero tampoco tono sostenido.
 * La parte grave (`lowRatio`) solo sube un paso alto móvil hasta [WIND_MAX_HZ].
 *
 * Tiene su réplica en Dart (`test/features/room/data/wind_suppressor_model.dart`)
 * con las mismas constantes y el mismo orden: un cambio aquí va también allí
 * y en `ios/Runner/WindSuppressor.swift`. Sin asignar memoria
 * por tramo salvo que llegue uno más largo que los anteriores.
 */
internal class WindSuppressor(private val sampleRate: Double) {
    private val decimation = max(1, (sampleRate / PITCH_RATE_HZ).roundToInt())
    private val minLag: Int
    private val maxLag: Int
    private val window: Int
    private val history: DoubleArray
    private var pending: DoubleArray

    private val base1 = Biquad.highPass(BASE_HZ, sampleRate, Q4_A)
    private val base2 = Biquad.highPass(BASE_HZ, sampleRate, Q4_B)
    private val moving = Biquad.highPass(WIND_MIN_HZ, sampleRate, Q2)
    private val bandHigh1 = Biquad.highPass(PITCH_LOW_HZ, sampleRate, Q4_A)
    private val bandHigh2 = Biquad.highPass(PITCH_LOW_HZ, sampleRate, Q4_B)
    private val bandLow1 = Biquad.lowPass(PITCH_HIGH_HZ, sampleRate, Q4_A)
    private val bandLow2 = Biquad.lowPass(PITCH_HIGH_HZ, sampleRate, Q4_B)

    private val windAttack = exp(-FRAME_S / WIND_ATTACK_S)
    private val windRelease = exp(-FRAME_S / WIND_RELEASE_S)
    private val gainDown = exp(-1 / (GAIN_DOWN_S * sampleRate))
    private val gainUpVoice = exp(-1 / (GAIN_UP_VOICE_S * sampleRate))
    private val gainUp = exp(-1 / (GAIN_UP_S * sampleRate))
    private val holdFrames = (VOICE_HOLD_S / FRAME_S).roundToInt()

    private var phase = 0
    private var hold = 0
    /** Últimos [VOICE_WINDOW_FRAMES] tramos con tono (bits, el más nuevo abajo). */
    private var voicedBits = 0
    /** Cantidad de grave por `lowRatio`, de 0 a 1: mueve el paso alto móvil. */
    private var wind = 0.0
    /** Cantidad de compuerta, de 0 a 1: sonido fuerte sin voz. */
    private var gate = 0.0
    private var gain = 1.0
    private var pitch = 0.0
    private var frameTotal = 0.0
    private var frameHigh = 0.0

    /** Tramos procesados y con la compuerta cerrada, y energía de entrada y salida en estos. */
    var frames = 0L
        private set
    var windFrames = 0L
        private set
    var inEnergy = 0.0
        private set
    var outEnergy = 0.0
        private set

    /** Rasgos del último tramo, para [WindFeatures]: parte grave, nivel, tono y voz. */
    var lastLowRatio = 0.0
        private set
    var lastLevelDb = -200.0
        private set
    val lastPitch get() = pitch
    var lastVoice = false
        private set

    init {
        val decRate = sampleRate / decimation
        minLag = floor(decRate / PITCH_MAX_HZ).toInt()
        maxLag = ceil(decRate / PITCH_MIN_HZ).toInt()
        window = (PITCH_WINDOW_S * decRate).roundToInt()
        history = DoubleArray(window + maxLag + 1)
        pending = DoubleArray(ceil(sampleRate * FRAME_S / decimation).toInt() + 1)
    }

    /** Procesa en el sitio las [count] primeras muestras de [x]. */
    fun process(x: FloatArray, count: Int) {
        analyze(x, count)
        val total = frameTotal
        val high = frameHigh
        val voice = updateVoice(pitch)
        val level = if (count > 0) db(total / count) else -200.0
        val lowRatio = if (total > 0) 1 - high / total else 0.0
        lastLowRatio = lowRatio
        lastLevelDb = level
        lastVoice = voice
        updateWind(level, lowRatio, voice)
        updateGate(level, voice)
        val out = apply(x, count, voice)
        frames++
        if (gate >= WIND_ON_AMOUNT) {
            windFrames++
            inEnergy += total
            outEnergy += out
        }
    }

    /**
     * Primera pasada: paso alto base en el sitio, banda del tono diezmada al
     * historial y fuerza del tono. Deja en [frameTotal] la energía total y
     * en [frameHigh] la que queda tras el paso alto base (campos y no un par,
     * para no asignar memoria por tramo).
     */
    private fun analyze(x: FloatArray, count: Int) {
        if (pending.size < count / decimation + 1) pending = DoubleArray(count / decimation + 1)
        var total = 0.0
        var high = 0.0
        var fresh = 0
        for (i in 0 until count) {
            val s = x[i].toDouble()
            total += s * s
            val band = bandLow2.next(bandLow1.next(bandHigh2.next(bandHigh1.next(s))))
            if (++phase >= decimation) {
                phase = 0
                pending[fresh++] = band
            }
            val y = base2.next(base1.next(s))
            high += y * y
            x[i] = y.toFloat()
        }
        if (fresh > 0) {
            val keep = history.size - fresh
            System.arraycopy(history, fresh, history, 0, keep)
            System.arraycopy(pending, 0, history, keep, fresh)
            pitch = pitchStrength()
        }
        frameTotal = total
        frameHigh = high
    }

    /**
     * Hay voz si al menos [VOICE_MIN_FRAMES] de los últimos
     * [VOICE_WINDOW_FRAMES] tramos tuvieron tono, o si eso pasó en los últimos
     * [VOICE_HOLD_S]. Las ventanas con tono sueltas (el soplido las tiene) no
     * cuentan.
     */
    private fun updateVoice(pitch: Double): Boolean {
        val mask = (1 shl VOICE_WINDOW_FRAMES) - 1
        voicedBits = ((voicedBits shl 1) or (if (pitch >= VOICED_CORR) 1 else 0)) and mask
        if (Integer.bitCount(voicedBits) >= VOICE_MIN_FRAMES) {
            hold = holdFrames
        } else if (hold > 0) {
            hold--
        }
        return hold > 0
    }

    /** Sigue el viento y mueve el paso alto móvil con él. */
    private fun updateWind(level: Double, lowRatio: Double, voice: Boolean) {
        val start = if (voice) VOICE_LOW_START else LOW_RATIO_START
        val full = if (voice) VOICE_LOW_FULL else LOW_RATIO_FULL
        val target = if (level >= MIN_LEVEL_DB) ((lowRatio - start) / (full - start)).coerceIn(0.0, 1.0) else 0.0
        val coef = if (target > wind) windAttack else windRelease
        wind = coef * wind + (1 - coef) * target
        val cutoff = WIND_MIN_HZ * (WIND_MAX_HZ / WIND_MIN_HZ).pow(wind)
        moving.tune(BiquadFilter.HIGH_PASS, cutoff, sampleRate, Q2, 0.0)
    }

    /**
     * Cierra la compuerta sin voz, en un tramo sin tono y sobre
     * [GATE_LEVEL_DB]; con voz la abre de golpe y en silencio, poco a poco.
     */
    private fun updateGate(level: Double, voice: Boolean) {
        val target = if (!voice && pitch < VOICED_CORR && level >= GATE_LEVEL_DB) 1.0 else 0.0
        val coef = if (target > gate) windAttack else windRelease
        gate = if (voice) 0.0 else coef * gate + (1 - coef) * target
    }

    /** Segunda pasada: paso alto móvil y ganancia suavizada; da la energía de salida. */
    private fun apply(x: FloatArray, count: Int, voice: Boolean): Double {
        val goal = if (voice) 1.0 else 10.0.pow(-MAX_ATT_DB * gate / 20)
        val up = if (voice) gainUpVoice else gainUp
        var out = 0.0
        for (i in 0 until count) {
            val c = if (goal < gain) gainDown else up
            gain = c * gain + (1 - c) * goal
            val y = moving.next(x[i].toDouble()) * gain
            out += y * y
            x[i] = y.toFloat()
        }
        return out
    }

    /** Pone a cero la estadística. */
    fun resetStats() {
        frames = 0
        windFrames = 0
        inEnergy = 0.0
        outEnergy = 0.0
    }

    /**
     * Mayor máximo local de la autocorrelación normalizada entre los retardos
     * de [PITCH_MAX_HZ] y [PITCH_MIN_HZ]; 0 sin picos o con poca energía.
     */
    private fun pitchStrength(): Double {
        val end = history.size
        val start = end - window
        var energy = 0.0
        for (i in start until end) energy += history[i] * history[i]
        if (db(energy / window) < PITCH_MIN_DB) return 0.0
        var best = 0.0
        var before = 0.0
        var previous = 0.0
        for (lag in minLag - 1..maxLag) {
            var cross = 0.0
            var lagged = 0.0
            for (i in start until end) {
                val b = history[i - lag]
                cross += history[i] * b
                lagged += b * b
            }
            val r = if (lagged > 0) cross / sqrt(energy * lagged) else 0.0
            if (lag > minLag && previous >= before && previous >= r && previous > best) best = previous
            before = previous
            previous = r
        }
        return best
    }

    private fun db(meanSquare: Double) =
        if (meanSquare <= 0) -200.0 else 10 * log10(meanSquare / (FULL_SCALE * FULL_SCALE))

    companion object {
        const val FULL_SCALE = 32768.0
        /** Paso alto base: el filtro de viento de antes. */
        const val BASE_HZ = 250.0
        /** Corte del paso alto móvil sin viento (transparente) y con viento pleno. */
        const val WIND_MIN_HZ = 30.0
        const val WIND_MAX_HZ = 500.0
        /** Parte grave del tramo con la que el viento va de 0 a 1, sin voz. */
        const val LOW_RATIO_START = 0.45
        const val LOW_RATIO_FULL = 0.65
        /** Lo mismo con voz: el grave tiene que dominar mucho más. */
        const val VOICE_LOW_START = 0.75
        const val VOICE_LOW_FULL = 0.90
        /** Por debajo de este nivel (dBFS) no hay viento que quitar. */
        const val MIN_LEVEL_DB = -60.0
        /** Banda, frecuencia de análisis y rango del tono. */
        const val PITCH_LOW_HZ = 500.0
        const val PITCH_HIGH_HZ = 1500.0
        const val PITCH_RATE_HZ = 4000.0
        const val PITCH_MIN_HZ = 80.0
        const val PITCH_MAX_HZ = 400.0
        const val PITCH_WINDOW_S = 0.040
        const val PITCH_MIN_DB = -70.0
        /**
         * Fuerza del tono desde la que un tramo tiene tono; cuántos de los
         * últimos tramos tienen que tenerlo para que haya voz, y cuánto dura.
         */
        const val VOICED_CORR = 0.55
        const val VOICE_WINDOW_FRAMES = 5
        const val VOICE_MIN_FRAMES = 3
        const val VOICE_HOLD_S = 0.250
        /** Nivel (dBFS) desde el que la compuerta se cierra sin voz. */
        const val GATE_LEVEL_DB = -45.0
        /** Atenuación general con la compuerta cerrada. */
        const val MAX_ATT_DB = 20.0
        const val WIND_ATTACK_S = 0.020
        const val WIND_RELEASE_S = 0.300
        const val GAIN_DOWN_S = 0.010
        const val GAIN_UP_VOICE_S = 0.010
        const val GAIN_UP_S = 0.300
        /** Desde aquí el tramo cuenta como atenuado (compuerta) en la estadística. */
        const val WIND_ON_AMOUNT = 0.5
        const val FRAME_S = 0.010
        private const val Q4_A = 0.5411961
        private const val Q4_B = 1.3065630
        private const val Q2 = 0.70710678
    }
}
