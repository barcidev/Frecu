package com.frecu.frecu

import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Rasgos del micrófono para calibrar el supresor de viento; solo se miden y
 * se registran, no cambian su decisión. [measure] toma el tramo crudo (antes
 * del supresor) y calcula la parte de la energía por encima de [HIGH_HZ]
 * (paso alto Butterworth de 4.º orden) y la tasa de cruces por cero; el
 * soplido de banda ancha tiene más de las dos que la voz. [record] acumula
 * en histogramas fijos (sin asignar memoria por tramo) estos rasgos y los
 * del [WindSuppressor] (parte grave, tono, voz y nivel); `WindFilter.stats`
 * los entrega y los pone a cero, y `WindFilterDataSource` saca mediana y p90.
 *
 * Tiene su réplica en Dart (`test/features/room/data/wind_features_model.dart`)
 * con las mismas constantes.
 */
internal class WindFeatures(sampleRate: Double) {
    private val high1 = Biquad.highPass(HIGH_HZ, sampleRate, Q4_A)
    private val high2 = Biquad.highPass(HIGH_HZ, sampleRate, Q4_B)
    private var previous = 0.0

    /** Parte de la energía del último tramo sobre [HIGH_HZ], de 0 a 1. */
    var highRatio = 0.0
        private set

    /** Cruces por cero del último tramo entre pares de muestras, de 0 a 1. */
    var zeroCrossings = 0.0
        private set

    /** Histogramas de 0 a 100 % y de [LEVEL_MIN_DB] a 0 dBFS, de 1 en 1. */
    val lowHist = IntArray(101)
    val pitchHist = IntArray(101)
    val highHist = IntArray(101)
    val zcrHist = IntArray(101)
    val levelHist = IntArray(-LEVEL_MIN_DB.toInt() + 1)
    var levelMax = -200.0
        private set
    var voicedFrames = 0L
        private set
    var frames = 0L
        private set

    /** Mide el tramo crudo de [count] muestras de [x] sin cambiarlo. */
    fun measure(x: FloatArray, count: Int) {
        var total = 0.0
        var high = 0.0
        var crossings = 0
        var prev = previous
        for (i in 0 until count) {
            val s = x[i].toDouble()
            total += s * s
            val y = high2.next(high1.next(s))
            high += y * y
            if ((s >= 0) != (prev >= 0)) crossings++
            prev = s
        }
        previous = prev
        highRatio = if (total > 0) high / total else 0.0
        zeroCrossings = if (count > 0) crossings.toDouble() / count else 0.0
    }

    /** Suma el último tramo a los histogramas con los rasgos del supresor. */
    fun record(lowRatio: Double, pitch: Double, voice: Boolean, levelDb: Double) {
        lowHist[percent(lowRatio)]++
        pitchHist[percent(pitch)]++
        highHist[percent(highRatio)]++
        zcrHist[percent(zeroCrossings)]++
        val bin = (levelDb - LEVEL_MIN_DB).roundToInt().coerceIn(0, levelHist.size - 1)
        levelHist[bin]++
        levelMax = max(levelMax, levelDb)
        if (voice) voicedFrames++
        frames++
    }

    /** Pone a cero los histogramas. */
    fun reset() {
        lowHist.fill(0)
        pitchHist.fill(0)
        highHist.fill(0)
        zcrHist.fill(0)
        levelHist.fill(0)
        levelMax = -200.0
        voicedFrames = 0
        frames = 0
    }

    private fun percent(v: Double) = (v * 100).roundToInt().coerceIn(0, 100)

    companion object {
        /** Desde aquí cuenta la energía alta, la del soplido de banda ancha. */
        const val HIGH_HZ = 2000.0
        /** Nivel más bajo del histograma; lo de abajo cae en su primer cajón. */
        const val LEVEL_MIN_DB = -120.0
        private const val Q4_A = 0.5411961
        private const val Q4_B = 1.3065630
    }
}
