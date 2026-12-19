package funkinIE.game.audio;

import core.audio.Sound;
import core.schema.data.song.SongConfig;

class InstAudio {
	public var track:Sound;
	public var onReady:() -> Void;

	public function new() {}

	public function load(SONG:SongConfig, onFinish:() -> Void):Sound {
		clear();

		if (SONG.absolutePath != null) {
			var path = SONG.absolutePath + '/audio/Inst' + (SONG.instPrefix ?? '') + '.ogg';
			track = createFromAbsPath(path, onFinish);
		} else
			track = createFromAssets('Inst' + (SONG.instPrefix ?? ''), onFinish);

		return track;
	}

	function createFromAbsPath(path:String, onFinish:() -> Void):Sound {
		if (!Paths.exists(path))
			return null;
		var sound = new Sound(MUSIC, path);
		setupCallbacks(sound, onFinish);
		return sound;
	}

	function createFromAssets(path:String, onFinish:() -> Void):Sound {
		var sound = new Sound(MUSIC, Paths.getPath(path, 'songAudio'));
		setupCallbacks(sound, onFinish);
		return sound;
	}

	function setupCallbacks(sound:Sound, onFinish:() -> Void):Void {
		sound.volume = 1.0;
		if (onFinish != null) {
			// streams load in the constructor, before onLoaded is set -JloorDev
			sound.onComplete = onFinish;
			sound.onLoaded = () -> {
				sound.onComplete = onFinish;
			};
		}
	}

	public function play():Void {
		if (track != null)
			track.play();
	}

	public function pause():Void {
		if (track != null)
			track.pause();
	}

	public function resume():Void {
		if (track != null)
			track.resume();
	}

	public function stop():Void {
		if (track != null)
			track.stop();
	}

	public function setTime(time:Float):Void {
		if (track != null)
			track.time = time;
	}

	public function clear():Void {
		if (track != null) {
			track.stop();
			track.destroy();
			track = null;
		}
	}

	public function destroy():Void {
		clear();
		onReady = null;
	}
}