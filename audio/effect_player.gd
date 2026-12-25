extends AudioStreamPlayer
## Les bruitages brefs se superposent sans interrompre le signal de conduite.
## Les effets composés démarrent leurs couches dans l’ordre du mixage.

const Run := preload("res://arcade/run.gd")
const SPIDER_EXPLOSION = preload("res://audio/boss/spider-explosion.ogg")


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
		"michu_explosion":
			play_sample(sample, 0.0, 0.85)
		"michu_boss_explosion":
			play_sample(sample, 3.0, 0.46)
		"boss_barrage":
			play_sample(sample, 1.0, 0.82)
		Run.AttackSpell.EAGLE, Run.AttackSpell.SUPER_EAGLE, Run.AttackSpell.MEGA_EAGLE:
			play_sample(samples["gwen_eagle_hit"], -3.0)
			play_sample(sample)
		"spell_super_eagle", "spell_mega_eagle":
			var pitch := 1.16 if kind == "spell_super_eagle" else 0.79
			play_sample(samples["eagle_ignition"], -2.0, pitch)
			play_sample(sample, 0.0, pitch)
		"spell_super_saw":
			play_sample(sample, -4.0, 0.72)
			play_sample(sample, 0.0, 1.22)
		"gwen_saw_blocked":
			play_sample(sample, 0.0, 1.24)
		"spell_saw_impact":
			play_sample(sample, 0.0, 0.82)
		"spell_saw_ricochet":
			play_sample(sample, -11.0)
		"jackie_boss_started", "jackie_boss_drift", "jackie_boss_escape":
			play_sample(sample, -4.0)
		"jackie_disco_drop":
			play_sample(sample, -8.0)
		"jackie_attack_hypnosis", "jackie_attack_hotdog":
			play_sample(sample, -5.0)
		"spider_sweep_started":
			play_sample(sample, -7.0)
		"spider_charge_fired":
			play_sample(SPIDER_EXPLOSION, -14.0, 1.17)
			play_sample(sample, -5.0)
		"spider_blast_hit":
			play_sample(sample, 0.0, 0.80)
		"snowplow_bank_hit":
			play_sample(sample, -6.0, 0.83)
		_:
			play_sample(sample)
