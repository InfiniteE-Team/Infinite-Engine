package core.video;

#if VIDEO_ALLOWED
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSignal.FlxTypedSignal;
import lime.media.VideoFrame;
import lime.media.VideoFrameFormat;
import lime.media.VideoSource;
import openfl.display.BitmapData;

class LimeVideoBridge extends FlxSprite {
	public var onFormatSetup(default, null):FlxTypedSignal<Void->Void> = new FlxTypedSignal<Void->Void>();
	public var onEndReached(default, null):FlxTypedSignal<Void->Void> = new FlxTypedSignal<Void->Void>();
	public var onEncounteredError(default, null):FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

	public var bitmapData(get, never):Null<BitmapData>;
	public var isLoaded(default, null):Bool = false;
	public var loopVideo:Bool = false;

	var _source:VideoSource = null;
	var _frame_:VideoFrame = new VideoFrame();
	var _videoBitmap:BitmapData = null;
	var _playing:Bool = false;
	var _paused:Bool = false;
	var _ended:Bool = false;
	var _error:String = null;
	var _disposed:Bool = false;
	var _volume:Float = 1.0;

	public function new(?x:Float = 0, ?y:Float = 0, ?smoothing:Bool = true) {
		super(x, y);
		antialiasing = smoothing;
		FlxG.signals.focusLost.add(onFocusLost);
		FlxG.signals.focusGained.add(onFocusGained);
	}

	public function loadVideo(path:String, loop:Bool = false):Bool {
		if (_disposed || path == null || path == '')
			return false;

		closeSource();
		loopVideo = loop;
		isLoaded = false;

		if (!VideoSource.isSupported) {
			onEncounteredError.dispatch('Video not supported in this build/platform');
			return false;
		}

		final source = new VideoSource();
		if (!source.open(path, VideoFrameFormat.BGRA)) {
			source.dispose();
			onEncounteredError.dispatch('Lime cant open "$path"');
			return false;
		}

		source.loops = loop ? 0x3FFFFFFF : 0;

		source.onComplete.add(() -> _ended = true);
		source.onError.add((message:String) -> _error = message);
		_source = source;
		return true;
	}

	public function playVideo():Bool {
		if (_disposed || _source == null)
			return false;
		_playing = true;
		_paused = false;
		applyVolume();
		_source.play();
		return true;
	}

	public function pauseVideo():Void {
		if (_disposed || !_playing || _source == null)
			return;
		_paused = true;
		_source.pause();
	}

	public function resumeVideo():Void {
		if (_disposed || !_playing || _source == null)
			return;
		_paused = false;
		_source.play();
	}

	public function stopVideo():Void {
		_playing = false;
		_paused = false;
		if (_source != null)
			_source.stop();
	}

	public function setVolume(value:Float):Void {
		_volume = value < 0 ? 0 : (value > 1 ? 1 : value);
		applyVolume();
	}

	function applyVolume():Void {
		if (_source != null)
			_source.gain = FlxG.sound.muted ? 0 : _volume * FlxG.sound.volume;
	}

	function onFocusLost():Void {
		if (FlxG.autoPause && _playing && !_paused && _source != null)
			_source.pause();
	}

	function onFocusGained():Void {
		if (FlxG.autoPause && _playing && !_paused && _source != null)
			_source.play();
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		if (_disposed || _source == null)
			return;

		if (_error != null) {
			final message = _error;
			_error = null;
			_playing = false;
			onEncounteredError.dispatch(message);
			return;
		}

		if (_ended) {
			_ended = false;
			_playing = false;
			onEndReached.dispatch();
			return;
		}

		if (!_playing || _paused)
			return;

		applyVolume();
		if (_source.readFrame(_frame_))
			uploadFrame();
	}

	function uploadFrame():Void {
		final first = _videoBitmap == null || _videoBitmap.width != _frame_.width || _videoBitmap.height != _frame_.height;
		if (first) {
			_videoBitmap = new BitmapData(_frame_.width, _frame_.height, true, 0xFF000000);
			loadGraphic(FlxGraphic.fromBitmapData(_videoBitmap, false, null, false));
		}

		final image = _videoBitmap.image;
		image.buffer.data.set(_frame_.data.subarray(0, _frame_.length));
		image.dirty = true;
		image.version++;
		dirty = true;

		if (first) {
			isLoaded = true;
			onFormatSetup.dispatch();
		}
	}

	override public function draw():Void {
		if (_videoBitmap != null)
			super.draw();
	}

	function closeSource():Void {
		if (_source != null) {
			_source.dispose();
			_source = null;
		}
		_playing = false;
		_paused = false;
		_ended = false;
		_error = null;
	}

	override public function destroy():Void {
		if (!_disposed) {
			_disposed = true;

			FlxG.signals.focusLost.remove(onFocusLost);
			FlxG.signals.focusGained.remove(onFocusGained);
			closeSource();

			onFormatSetup.removeAll();
			onEndReached.removeAll();
			onEncounteredError.removeAll();
			_videoBitmap = null;
		}
		super.destroy();
	}

	function get_bitmapData():Null<BitmapData> {
		return _videoBitmap;
	}
}
#end
