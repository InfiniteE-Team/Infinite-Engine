package funkinIE.game.objects.cutscenes;

import core.video.LimeVideoBridge;

#if VIDEO_ALLOWED
class SafeVideoSprite extends LimeVideoBridge {
	public var bitmap(get, never):SafeVideoSprite;

	public var onFormatSetupCompat(get, never):flixel.util.FlxSignal.FlxTypedSignal<Void->Void>;
	public var onEndReachedCompat(get, never):flixel.util.FlxSignal.FlxTypedSignal<Void->Void>;
	public var onEncounteredErrorCompat(get, never):flixel.util.FlxSignal.FlxTypedSignal<String->Void>;

	public var volume(get, set):Float;

	var _volumeValue:Float = 1.0;

	public function new(?x:Float = 0, ?y:Float = 0) {
		super(x, y, SaveData.data.antialiasing);
	}

	public function load(path:String, ?options:Array<String>):Bool {
		var loop = false;
		if (options != null) {
			for (opt in options) {
				if (opt != null && opt.indexOf('input-repeat=') == 0) {
					loop = true;
					break;
				}
			}
		}
		return loadVideo(path, loop);
	}

	public function play():Bool {
		return playVideo();
	}

	public function pause():Void {
		pauseVideo();
	}

	public function resume():Void {
		resumeVideo();
	}

	public function stop():Void {
		stopVideo();
	}

	function get_bitmap():SafeVideoSprite {
		return this;
	}

	function get_onFormatSetupCompat()
		return onFormatSetup;

	function get_onEndReachedCompat()
		return onEndReached;

	function get_onEncounteredErrorCompat()
		return onEncounteredError;

	function get_volume():Float
		return _volumeValue;

	function set_volume(v:Float):Float {
		_volumeValue = v;
		setVolume(v);
		return _volumeValue;
	}
}
#end
