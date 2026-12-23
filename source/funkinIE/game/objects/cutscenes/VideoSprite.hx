package funkinIE.game.objects.cutscenes;

#if VIDEO_ALLOWED
class VideoSprite extends SafeVideoSprite {
	public var finishCallback:Void->Void;
	public var errorCallback:String->Void;
	public var loadCallback:Void->Void;

	override public function new(?x:Float = 0, ?y:Float = 0, path:String, loop:Bool = false, ?loadCallback:Void->Void, ?finishCallback:Void->Void,
			?errorCallback:String->Void) {
		super(x, y);

		this.loadCallback = loadCallback;
		this.finishCallback = finishCallback;
		this.errorCallback = errorCallback;
		init(path, loop);
	}

	function init(path:String, loop:Bool):Void {
		antialiasing = SaveData.data.antialiasing;

		onEncounteredError.add(function(message:String) {
			Console.log('Video not load: $message', true);
			if (errorCallback != null)
				errorCallback(message);
		});

		onEndReached.add(function() {
			if (finishCallback != null)
				finishCallback();
		});

		onFormatSetup.add(function():Void {
			if (bitmapData != null) {
				final scale:Float = Math.min(FlxG.width / bitmapData.width, FlxG.height / bitmapData.height);
				setGraphicSize(bitmapData.width * scale, bitmapData.height * scale);
				updateHitbox();
				isLoaded = true;
				if (loadCallback != null)
					loadCallback();
			}
		});

		try {
			if (loadVideo(path, loop)) {
				playVideo();
			}
		} catch (e:Dynamic) {
			Console.log('Video not load!: $e', true);
		}
	}
}
#end
