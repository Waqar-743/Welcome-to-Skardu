extends AudioStreamPlayer3D
## Created only for speakers. No audio bus or analyser is required.
const RATE := 50
const CACHE := &"_villager_envelope"
var analysis: Envelope

# Held by the WAV resource so simultaneous speakers share the same work.
# The reference is one-way to avoid keeping the recording alive.
class Envelope:
	var bins := PackedFloat32Array()
	var peak := .035
	var total := 0
	var frames := 0
	var wide := false
	var channels := 1
	var rate := 0
	var data := PackedByteArray()

	func _init(clip: AudioStreamWAV):
		wide = clip.format == AudioStreamWAV.FORMAT_16_BITS
		channels = 2 if clip.stereo else 1
		rate = clip.mix_rate
		data = clip.data
		frames = data.size() / (channels * (2 if wide else 1))
		total = ceili(frames * float(RATE) / rate)

	func advance() -> void:
		# Analyse at most 320 ms of speech per frame, including on the web.
		for window in range(bins.size(), mini(total, bins.size() + 16)):
			var start := window * rate / RATE
			var end := mini(frames, (window + 1) * rate / RATE)
			var energy := 0.
			var count := 0
			# Stagger the sample locations to avoid a periodic tone landing
			# on the same zero crossing in every stratum.
			var width := maxi(1, (end - start) / 24)
			for frame in range(start, end, width):
				var offset := (count * 17 + window * 7) % width
				var index := mini(end - 1, frame + offset) * channels
				for ch in channels:
					var sample := data.decode_s16((index + ch) * 2) / 32768. if wide else data.decode_s8(index + ch) / 128.
					energy += sample * sample
					count += 1
			var rms := sqrt(energy / maxi(1, count))
			bins.append(rms)
			peak = maxf(peak, rms)
		if bins.size() == total:
			data = PackedByteArray()

func speak(clip: AudioStream) -> void:
	stop()
	stream = clip
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	max_distance = 24.
	unit_size = 2.5
	analysis = null
	if clip is AudioStreamWAV and clip.format in [AudioStreamWAV.FORMAT_8_BITS, AudioStreamWAV.FORMAT_16_BITS]:
		if not clip.has_meta(CACHE):
			clip.set_meta(CACHE, Envelope.new(clip))
		analysis = clip.get_meta(CACHE)
		if analysis.bins.size() < analysis.total:
			analysis.advance()
	play()

func openness() -> float:
	var t := get_playback_position()
	if not analysis or analysis.bins.is_empty():
		return (.5 + .5 * sin(t * 29. + sin(t * 12.))) * (.56 + .32 * sin(t * 7.))
	if analysis.bins.size() < analysis.total:
		analysis.advance()
	var f := t * RATE
	var last := analysis.bins.size() - 1
	var i := clampi(floori(f), 0, last)
	var rms := lerpf(analysis.bins[i], analysis.bins[mini(i + 1, last)], f - floorf(f))
	return smoothstep(.035, .78, rms / analysis.peak)
