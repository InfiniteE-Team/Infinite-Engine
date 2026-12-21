package core.audio;

import core.audio.Sound;

class MasterAudio {
	public static var masterVolume(default, set):Float = 1.0; // wip
	public static var musicVolume(default, set):Float = 1.0;
	public static var sfxVolume(default, set):Float = 1.0;

	public static var currentMusic:Sound = null;
	public static var activeSounds:Array<Sound> = [];

	public static function get_currentTrackPath():String
		return (currentMusic != null) ? currentMusic.soundPath : "";

	public static function playMusic(path:String, volume:Float = 1.0, ?bpm:Float = 102, ?looped:Bool = true):Sound {
		if (currentMusic != null && currentMusic.playing && currentMusic.soundPath == path)
			return currentMusic;

		if (bpm != null)
			RhythmCore.changeBPM(bpm);

		stopMusic();

		var music = new Sound(MUSIC, path, false);
		music.baseVolume = volume;
		music.looped = looped;
		music.autoDestroy = false;
		music.persist = true;
		music.onLoaded = function() {
			music.looped = looped;
			music.updateVolume();
			music.play(true);
		};
		currentMusic = music;
		FlxG.sound.music = music;
		music.loadFromPath(path);

		return music;
	}

	public static function playSFX(path:String, ?volume:Float = 1.0, ?pitch:Float = 1.0):Sound {
		var sfx = new Sound(SOUND, path, false);
		sfx.baseVolume = volume;
		sfx.playbackRate = pitch;

		sfx.onLoaded = function() {
			sfx.play(true);
		};

		sfx.onComplete = function() {
			activeSounds.remove(sfx);
			sfx.destroy();
		};

		var i = activeSounds.length;
		while (i-- > 0)
			if (!activeSounds[i].exists)
				activeSounds.splice(i, 1);

		activeSounds.push(sfx);
		FlxG.sound.list.add(sfx);
		sfx.loadFromPath(path);

		return sfx;
	}

	public static function stopMusic():Void {
		if (currentMusic != null) {
			currentMusic.stop();
			currentMusic.destroy();
			currentMusic = null;
			FlxG.sound.music = null;
		}
	}

	public static function pauseMusic():Void {
		if (currentMusic != null && currentMusic.playing)
			currentMusic.pause();
	}

	public static function resumeMusic():Void {
		if (currentMusic != null && !currentMusic.playing)
			currentMusic.resume();
	}

	public static function setGlobalPitch(rate:Float):Void {
		if (currentMusic != null)
			currentMusic.playbackRate = rate;
		for (sfx in activeSounds)
			sfx.playbackRate = rate;
	}

	static function set_masterVolume(v:Float):Float {
		masterVolume = v;
		refreshAllVolumes();
		return v;
	}

	static function set_musicVolume(v:Float):Float {
		musicVolume = v;
		if (currentMusic != null)
			currentMusic.updateVolume();
		return v;
	}

	static function set_sfxVolume(v:Float):Float {
		sfxVolume = v;
		for (sfx in activeSounds)
			sfx.updateVolume();
		return v;
	}

	static function refreshAllVolumes():Void {
		if (currentMusic != null)
			currentMusic.updateVolume();
		for (sfx in activeSounds)
			sfx.updateVolume();
	}
}
