package core.audio;

import flixel.sound.FlxSound;
import openfl.media.Sound as OpenFLSound;
import core.system.Memory;
import lime.media.vorbis.VorbisFile;
import lime.media.AudioBuffer;
import lime.media.AudioSource;

enum abstract SoundType(String) from String to String {
	var SOUND = "SOUND";
	var MUSIC = "MUSIC";
}

class Sound extends FlxSound {
	public static var streamedCache:Map<String, OpenFLSound> = new Map();

	public var soundType:SoundType;
	public var soundPath:String;
	public var onLoaded:() -> Void;

	public var baseVolume:Float = 1.0;

	public var playbackRate(default, set):Float = 1.0;

	public function new(type:SoundType, path:String, autoLoad:Bool = true) {
		super();
		this.soundType = type;
		this.soundPath = path;
		if (autoLoad)
			loadFromPath(path);
	}

	public function loadFromPath(path:String):Void {
		if (path == null)
			return;

		this.soundPath = path;
		var absPath = Paths.searchAbsolutePath(path);

		if (!Paths.exists(absPath)) {
			trace('Sound: File not found: $absPath');
			return;
		}

		var oflSound = streamedCache.get(absPath) ?? (isStreamable(absPath) ? Memory.getSoundAbs(absPath) : null);

		if (oflSound != null) {
			applySound(oflSound);
			return;
		}

		OpenFLSound.loadFromFile(absPath).onComplete(function(sound:OpenFLSound) {
			if (sound != null) {
				cacheAndApply(absPath, sound);
			}
		}).onError(function(error) {
			var streamed = openStream(absPath);
			if (streamed != null) {
				cacheAndApply(absPath, streamed);
				return;
			}
			var size = sys.FileSystem.exists(absPath) ? sys.FileSystem.stat(absPath).size : -1;
			trace('Sound: Error loading audio ($absPath) [size=$size]: $error');
		});
	}

	function cacheAndApply(absPath:String, sound:OpenFLSound):Void {
		streamedCache.set(absPath, sound);
		applySound(sound);
	}

	function applySound(oflSound:OpenFLSound):Void {
		var savedCallback = onComplete;
		var savedLooped = looped;
		load(oflSound);
		onComplete = savedCallback;
		looped = savedLooped;
		updateVolume();

		if (playbackRate != 1.0)
			this.pitch = playbackRate;

		if (onLoaded != null)
			onLoaded();
	}

	public function updateVolume():Void {
		var categoryMult = (soundType == MUSIC) ? MasterAudio.musicVolume : MasterAudio.sfxVolume;
		this.volume = baseVolume * categoryMult * MasterAudio.masterVolume;
	}

	private function set_playbackRate(value:Float):Float {
		playbackRate = value;
		if (this.playing)
			this.pitch = playbackRate;
		return playbackRate;
	}

	override public function play(ForceRestart:Bool = false, StartTime:Float = 0.0, ?EndTime:Float):FlxSound {
		var res = super.play(ForceRestart, StartTime, EndTime);
		if (playbackRate != 1.0)
			this.pitch = playbackRate;
		return res;
	}

	public static function isStreamable(absPath:String):Bool
		return #if lime_vorbis absPath.toLowerCase().endsWith('.ogg') #else false #end;

	public static function openStream(absPath:String):Null<OpenFLSound> {
		try {
			#if lime_vorbis
			var vorbis = VorbisFile.fromFile(absPath);
			if (vorbis != null) {
				var buf = AudioBuffer.fromVorbisFile(vorbis);
				if (buf != null)
					return OpenFLSound.fromAudioBuffer(buf);
			}
			#end
			var buffer = AudioBuffer.fromFile(absPath);
			if (buffer != null)
				return OpenFLSound.fromAudioBuffer(buffer);
		} catch (e:Dynamic) {
			trace('Sound: openStream error ($absPath): $e');
		}
		return null;
	}

	// lime 8.4.0 lmao
	public static function playTogether(sounds:Array<Sound>, startTimeMs:Float = 0):Bool {
		if (sounds == null || sounds.length == 0)
			return false;

		var valid:Array<Sound> = [];
		for (s in sounds) {
			if (s == null)
				continue;
			s.updateVolume();
			if (s.playbackRate != 1.0)
				s.pitch = s.playbackRate;
			s.time = startTimeMs;
			valid.push(s);
		}
		if (valid.length == 0)
			return false;

		#if (lime && !flash)
		var sources:Array<AudioSource> = [];
		for (s in valid) {
			var src = s.getLimeAudioSource();
			if (src == null) {
				s.play(false, startTimeMs);
				src = s.getLimeAudioSource();
			}
			if (src != null) {
				src.currentTime = Std.int(startTimeMs);
				sources.push(src);
			}
		}

		if (sources.length == valid.length && sources.length > 1) {
			AudioSource.playTogether(sources);
			return true;
		}
		#end

		for (s in valid)
			s.play(false, startTimeMs);

		return false;
	}

	public function getLimeAudioSource():Null<AudioSource> {
		#if (lime && !flash)
		var ch:Dynamic = Reflect.getProperty(this, "_channel");
		if (ch == null)
			return null;
		var src:Dynamic = Reflect.getProperty(ch, "__source");
		if (src == null)
			src = Reflect.getProperty(ch, "_source");
		return Std.isOfType(src, AudioSource) ? cast src : null;
		#else
		return null;
		#end
	}
}
