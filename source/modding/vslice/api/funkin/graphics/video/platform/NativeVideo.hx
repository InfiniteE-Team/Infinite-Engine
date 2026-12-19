package funkin.graphics.video.platform;

#if (hxvlc && VIDEO_ALLOWED)
import funkin.graphics.video.FunkinVideoSprite;

class NativeVideo extends FunkinVideoSprite implements IPlatformVideo {
	@:noCompletion
	public static final DEFAULT_LANGUAGE:String = 'English';

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);
	}

	public function loadAsset(assetPath:String, finishCallback:Void->Void):Bool {
		zIndex = 0;

		if (assetPath == null || assetPath == '')
			return false;

		precache(assetPath, getVideoFileOptions());

		if (bitmap == null) {
			trace('Could not load native video!');
			return false;
		}

		bitmap.onVideoFormatSetup.add(function():Void {
			if (bitmap != null && bitmap.bitmapData != null) {
				final scale:Float = Math.min(FlxG.width / bitmap.bitmapData.width, FlxG.height / bitmap.bitmapData.height);
				setGraphicSize(bitmap.bitmapData.width * scale, bitmap.bitmapData.height * scale);
				updateHitbox();
				screenCenter();
			}
		});

		if (finishCallback != null) {
			bitmap.onEncounteredError.add(function(msg:String):Void {
				trace('NativeVideo error: $msg');
				finishCallback();
			});

			bitmap.onEndReached.add(finishCallback);
		}

		return true;
	}

	function getVideoFileOptions():Array<String> {
		#if FEATURE_VIDEO_SUBTITLES
		return [':sub-language=none', ':audio-language=$DEFAULT_LANGUAGE'];
		#else
		return [];
		#end
	}

	public function startPlayback():Void {
		if (bitmap == null)
			return;
		play();
		showBitmap();
	}

	public function restartPlayback():Void {
		if (bitmap == null)
			return;
		bitmap.time = 0;
		resume();
	}

	public function pausePlayback():Void {
		if (bitmap == null)
			return;
		pause();
	}

	public function resumePlayback():Void {
		if (bitmap == null)
			return;
		resume();
	}

	public function hideBitmap():Void {
		visible = false;
	}

	public function showBitmap():Void {
		visible = true;
	}
}
#end
