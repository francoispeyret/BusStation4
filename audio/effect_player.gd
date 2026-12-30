extends AudioStreamPlayer
## Les bruitages brefs se superposent sans interrompre le signal de conduite.
## Les effets composés démarrent leurs couches dans l’ordre du mixage.

const Run := preload("res://arcade/run.gd")


func _init() -> void:
	var voices := AudioStreamPolyphonic.new()
	voices.polyphony = 12
	stream = voices


func play_sample(sample: AudioStream, gain_db := 0.0, pitch := 1.0, offset := 0.0) -> void:
	if playing:
		var playback := get_stream_playback() as AudioStreamPlaybackPolyphonic
		playback.play_stream(sample, offset, gain_db, pitch, AudioServer.PLAYBACK_TYPE_DEFAULT, bus)


func play_event(kind: String, samples: Dictionary) -> void:
	if not playing or not samples.has(kind):
		return
	var sample: AudioStream = samples[kind]
	match kind:
		"boss_explosion":
			play_sample(sample, -5.0, 1.19)
		"boss_barrage":
			play_sample(sample, 1.0, 0.82)
		Run.AttackSpell.EAGLE:
			play_sample(samples["gwen_eagle_hit"], -3.0)
			play_sample(sample)
		"gwen_saw_blocked":
			play_sample(sample, 0.0, 1.24)
		"spell_saw_impact":
			play_sample(sample, 0.0, 0.82)
		"spell_saw_ricochet":
			play_sample(sample, -11.0)
		"snowplow_bank_hit":
			play_sample(sample, -6.0, 0.83)
		_:
			play_sample(sample)
