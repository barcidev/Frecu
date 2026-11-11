package com.frecu.frecu

import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.pow

/** Un filtro de una curva del canal: `{filter, hz, q, db}`. */
internal data class ShareBand(
    val filter: BiquadFilter,
    val hz: Double,
    val q: Double,
    val db: Double,
)

/** Una curva de `setTone`: pre-ganancia y filtros, en orden. */
internal data class ShareTone(val preGainDb: Double, val bands: List<ShareBand>) {
    companion object {
        private val FILTERS = mapOf(
            "highPass" to BiquadFilter.HIGH_PASS,
            "lowShelf" to BiquadFilter.LOW_SHELF,
            "peaking" to BiquadFilter.PEAKING,
            "highShelf" to BiquadFilter.HIGH_SHELF,
        )

        /** La curva de un mapa `{preGainDb, bands}` del canal, o nulo si no se entiende. */
        fun parse(raw: Any?): ShareTone? {
            val map = raw as? Map<*, *> ?: return null
            val preGainDb = (map["preGainDb"] as? Number)?.toDouble() ?: return null
            val list = map["bands"] as? List<*> ?: return null
            val bands = list.map { item ->
                val band = item as? Map<*, *> ?: return null
                ShareBand(
                    filter = FILTERS[band["filter"]] ?: return null,
                    hz = (band["hz"] as? Number)?.toDouble() ?: return null,
                    q = (band["q"] as? Number)?.toDouble() ?: return null,
                    db = (band["db"] as? Number)?.toDouble() ?: 0.0,
                )
            }
            return ShareTone(preGainDb, bands)
        }
    }
}

/**
 * Ecualizador del audio compartido en quien oye: tramos estéreo intercalados
 * en coma flotante (±1) → pre-ganancia → los filtros de la curva de la salida
 * actual, por canal → limitador suave enlazado (una sola envolvente con el
 * pico de los dos canales). Dart envía las dos curvas ([setTone]) y el
 * reproductor dice cuál es la salida ([setHeadphones]).
 *
 * Sin clics: la primera curva se aplica de golpe; después, una vez por tramo,
 * cada parámetro se acerca a su objetivo con una constante de 50 ms (dB y Q en
 * lineal, Hz en escala logarítmica) y los filtros que se movieron se
 * re-sintonizan conservando su estado. Antes de la primera curva solo limita.
 *
 * [process] corre en un solo hilo de audio; [setTone] y [setHeadphones]
 * pueden llegar desde cualquiera.
 */
internal class ShareAudioEq {
    private val lock = Any()
    private var builtIn: ShareTone? = null
    private var headphones: ShareTone? = null

    @Volatile
    private var onHeadphones = false

    // Estado del hilo de audio.
    private var rate = 0.0
    private var limiter: SoftLimiter? = null
    private var kinds: Array<BiquadFilter>? = null
    private var hz = DoubleArray(0)
    private var q = DoubleArray(0)
    private var db = DoubleArray(0)
    private var preGainDb = 0.0
    private var preGain = 1.0
    private var left = emptyArray<Biquad>()
    private var right = emptyArray<Biquad>()

    /** Las curvas del altavoz o auricular del teléfono y de audífonos. */
    fun setTone(builtIn: ShareTone, headphones: ShareTone) {
        synchronized(lock) {
            this.builtIn = builtIn
            this.headphones = headphones
        }
    }

    /** Verdadero si la salida real no es del teléfono (cable, USB, Bluetooth). */
    fun setHeadphones(value: Boolean) {
        onHeadphones = value
    }

    /** Ecualiza y limita en su sitio [count] tramos estéreo de [frames]. */
    fun process(frames: FloatArray, count: Int, sampleRate: Int) {
        val sr = sampleRate.toDouble()
        if (sr != rate || limiter == null) {
            rate = sr
            limiter = SoftLimiter(sr, FULL_SCALE, THRESHOLD_DB, CEILING_DB)
            kinds = null
        }
        val limit = limiter ?: return
        val goal = synchronized(lock) { if (onHeadphones) headphones else builtIn }
        if (goal != null) follow(goal, count / sr)
        val tuned = kinds != null
        val bands = if (tuned) left.size else 0
        for (i in 0 until count) {
            var l = frames[2 * i].toDouble()
            var r = frames[2 * i + 1].toDouble()
            if (tuned) {
                l *= preGain
                r *= preGain
                for (k in 0 until bands) {
                    l = left[k].next(l)
                    r = right[k].next(r)
                }
            }
            val gain = limit.gain(max(abs(l), abs(r)))
            frames[2 * i] = limit.fold(l * gain).toFloat()
            frames[2 * i + 1] = limit.fold(r * gain).toFloat()
        }
    }

    /** Acerca la curva actual a [goal] durante [seconds]. */
    private fun follow(goal: ShareTone, seconds: Double) {
        if (!sameShape(goal)) {
            snap(goal)
            return
        }
        val k = 1 - exp(-seconds / SMOOTH_S)
        val nextPre = approach(preGainDb, goal.preGainDb, k)
        if (nextPre != preGainDb) {
            preGainDb = nextPre
            preGain = 10.0.pow(preGainDb / 20)
        }
        goal.bands.forEachIndexed { i, band -> step(i, band, k) }
    }

    /** Verdadero si [goal] tiene los mismos filtros, en el mismo orden. */
    private fun sameShape(goal: ShareTone): Boolean {
        val current = kinds ?: return false
        return current.size == goal.bands.size &&
            goal.bands.indices.all { current[it] == goal.bands[it].filter }
    }

    /** Acerca el filtro [i] a [band] y lo re-sintoniza si se movió. */
    private fun step(i: Int, band: ShareBand, k: Double) {
        val nextHz = if (hz[i] > 0 && band.hz > 0) {
            val log = approach(ln(hz[i]), ln(band.hz), k)
            if (log == ln(band.hz)) band.hz else exp(log)
        } else {
            band.hz
        }
        val nextQ = approach(q[i], band.q, k)
        val nextDb = approach(db[i], band.db, k)
        if (nextHz == hz[i] && nextQ == q[i] && nextDb == db[i]) return
        hz[i] = nextHz
        q[i] = nextQ
        db[i] = nextDb
        left[i].tune(band.filter, nextHz, rate, nextQ, nextDb)
        right[i].tune(band.filter, nextHz, rate, nextQ, nextDb)
    }

    /** Aplica [goal] de golpe, con filtros nuevos. */
    private fun snap(goal: ShareTone) {
        val bands = goal.bands
        kinds = Array(bands.size) { bands[it].filter }
        hz = DoubleArray(bands.size) { bands[it].hz }
        q = DoubleArray(bands.size) { bands[it].q }
        db = DoubleArray(bands.size) { bands[it].db }
        left = Array(bands.size) { bands[it].let { b -> Biquad.of(b.filter, b.hz, rate, b.q, b.db) } }
        right = Array(bands.size) { bands[it].let { b -> Biquad.of(b.filter, b.hz, rate, b.q, b.db) } }
        preGainDb = goal.preGainDb
        preGain = 10.0.pow(preGainDb / 20)
    }

    /** Un paso de [x] hacia [target]; cuando ya casi llega, llega. */
    private fun approach(x: Double, target: Double, k: Double): Double =
        if (abs(target - x) < EPSILON) target else x + (target - x) * k

    private companion object {
        const val FULL_SCALE = 1.0
        const val THRESHOLD_DB = -3.0
        const val CEILING_DB = -1.0
        const val SMOOTH_S = 0.050
        const val EPSILON = 1e-4
    }
}
