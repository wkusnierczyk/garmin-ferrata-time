package io.github.wkusnierczyk.ferrata.audio

import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * The tones of #122's mock-up (`mocks/sound-cues`, `TONES`), as notes of a frequency (Hz) and a
 * length (ms). Prompts climb and end on their highest, longest note; confirmations step down. The
 * phone plays them an octave lower than the watch, which a phone's speaker carries better.
 */
enum class Tone(val notes: List<Pair<Int, Int>>) {
    /** Ask: up C7 E7 G7. */
    ASK(listOf(2093 to 90, 2637 to 90, 3136 to 220)),

    /** Failed: down E6 B5. */
    FAIL(listOf(1319 to 150, 988 to 330)),

    /** Done: down G7 C7. */
    DONE(listOf(3136 to 70, 2093 to 140)),

    /** Done closing: G7 E7 C7. */
    DONE_CLOSING(listOf(3136 to 70, 2637 to 70, 2093 to 200)),

    /** Done low: C7 G6. */
    DONE_LOW(listOf(2093 to 70, 1568 to 170)),

    /** Tick: one short E7. */
    TICK(listOf(2637 to 45)),

    /** Heads-up: up E7 A7; a spoken cue's (#231) when no voice can say it. */
    HEADS_UP(listOf(2637 to 70, 3520 to 140)),
    ;

    /** The notes the phone plays: the watch's, an octave lower. */
    val phoneNotes: List<Pair<Int, Int>> get() = notes.map { (hz, ms) -> hz / 2 to ms }

    /** The tone's length in milliseconds. */
    val durationMs: Int get() = notes.sumOf { it.second }
}

/** Renders notes as 16-bit mono PCM, for an `AudioTrack`; pure, so the JVM tests check it. */
object ToneSynth {
    const val SAMPLE_RATE = 44_100

    /** Attack in seconds; each note then decays exponentially to silence at its end. */
    private const val ATTACK_S = 0.008
    private const val PEAK = 0.8
    private const val HARMONIC = 0.18

    fun render(notes: List<Pair<Int, Int>>, sampleRate: Int = SAMPLE_RATE): ShortArray {
        val lengths = notes.map { (_, ms) -> (ms.toLong() * sampleRate / 1000).toInt() }
        val out = ShortArray(lengths.sum())
        var offset = 0
        notes.forEachIndexed { i, (hz, _) ->
            val n = lengths[i]
            val attack = min(n, (ATTACK_S * sampleRate).roundToInt())
            // Decay from the peak to -60 dB over the note, as the mock's exponential ramp.
            val decay = ln(1000.0) / (n - attack).coerceAtLeast(1)
            for (k in 0 until n) {
                val t = k.toDouble() / sampleRate
                val envelope = if (k < attack) k.toDouble() / attack else exp(-decay * (k - attack))
                // A sine with a little of its octave above, as the mock's sine and triangle.
                val wave = sin(2 * PI * hz * t) + HARMONIC * sin(2 * PI * 2 * hz * t)
                val sample = PEAK * envelope * wave / (1 + HARMONIC)
                out[offset + k] = (sample * Short.MAX_VALUE).roundToInt().toShort()
            }
            offset += n
        }
        return out
    }
}
