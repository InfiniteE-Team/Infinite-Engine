package funkinIE.game.audio;

import flixel.sound.FlxSound;
import flixel.group.FlxGroup.FlxTypedGroup;
import core.schema.data.song.SongConfig;
import core.audio.Sound;

// Class for the gameplay audio
class SongAudio extends FlxTypedGroup<FlxSound> {
	public var instAudio:InstAudio;
	public var vocalsAudio:VoicesPack;

	public var inst(get, never):Sound;
	public var vocals(get, never):Sound;
	public var vocalsGroup(get, never):Array<Sound>;
	public var vocalsMap(get, never):Map<String, Sound>;
	public var playerVocals(get, never):Array<Sound>;

	public var onInstReady(get, set):() -> Void;

	public var soundMisses:Array<FlxSound> = [];

	public function new() {
		super();
		instAudio = new InstAudio();
		vocalsAudio = new VoicesPack();
	}

	inline function get_inst():Sound
		return instAudio.track;

	inline function get_vocals():Sound
		return vocalsAudio.main;

	inline function get_vocalsGroup():Array<Sound>
		return vocalsAudio.group;

	inline function get_vocalsMap():Map<String, Sound>
		return vocalsAudio.map;

	inline function get_playerVocals():Array<Sound>
		return vocalsAudio.playerVocals;

	inline function get_onInstReady():() -> Void
		return instAudio.onReady;

	inline function set_onInstReady(val:() -> Void):() -> Void
		return instAudio.onReady = val;

	public function loadSong(SONG:SongConfig, needVoices:Bool = true, onfinish:() -> Void):Void {
		forEachAlive(function(s:FlxSound) {
			s.stop();
			s.destroy();
		});
		clear();

		instAudio.clear();
		vocalsAudio.clear();

		for (miss in soundMisses) {
			FlxG.sound.list.remove(miss, true);
			miss.destroy();
		}
		soundMisses = [];

		FlxG.sound.list.forEachDead(function(s) {
			FlxG.sound.list.remove(s, true);
			s.destroy();
		});

		var loadedInst = instAudio.load(SONG, onfinish);
		if (loadedInst != null)
			add(loadedInst);

		if (needVoices) {
			vocalsAudio.load(SONG, function(voice:Sound) {
				add(voice);
			});
		}

		for (i in 1...3) {
			var miss = new FlxSound();
			miss.load(Paths.sound('game/general/sounds/misses/missnote' + i), false);
			miss.looped = false;
			FlxG.sound.list.add(miss);
			soundMisses.push(miss);
		}
	}

	public function playAll():Void {
		if (inst == null)
			return;

		var startTime = inst.time;
		vocalsAudio.setTime(startTime);

		var stems:Array<Sound> = [];
		forEachAlive(function(s:FlxSound) {
			var sound = Std.isOfType(s, Sound) ? cast(s, Sound) : null;
			if (sound != null)
				stems.push(sound);
			else if (s != null)
				s.play();
		});

		Sound.playTogether(stems, startTime);
	}

	public function volumeVocs(SONG:SongConfig, isMiss:Bool, elapsed:Float):Void
		vocalsAudio.updateVolume(SONG, isMiss, elapsed);

	public function resyncVocals():Void {
		if (inst == null || !inst.playing)
			return;
		vocalsAudio.resync(inst.time);
	}

	public function onMiss():Void {
		vocalsAudio.muteOnMiss();

		if (soundMisses.length > 0) {
			var randomMiss = FlxG.random.getObject(soundMisses);
			randomMiss.volume = FlxG.random.float(0.1, 0.2);
			randomMiss.play(true);
		}
	}

	public function pauseAll():Void
		forEachAlive(function(s:FlxSound) s.pause());

	public function resumeAll():Void
		forEachAlive(function(s:FlxSound) s.resume());

	public function stopAll():Void
		forEachAlive(function(s:FlxSound) s.stop());

	public function setVocalVolumeByName(charName:String, vol:Float):Void
		vocalsAudio.setVolumeByName(charName, vol);

	public function setTime(time:Float):Void {
		instAudio.setTime(time);
		vocalsAudio.setTime(time);
	}

	override public function destroy():Void {
		super.destroy();
		if (instAudio != null) {
			instAudio.destroy();
			instAudio = null;
		}
		if (vocalsAudio != null) {
			vocalsAudio.destroy();
			vocalsAudio = null;
		}

		for (miss in soundMisses) {
			FlxG.sound.list.remove(miss, true);
			miss.destroy();
		}
		soundMisses = null;
	}
}
