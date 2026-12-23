package funkinIE.cutscenes;

#if VIDEO_ALLOWED
import core.video.LimeVideoBridge;

class VideoState extends LimeVideoBridge {
	public var finishCallback:Void->Void;
	public var errorCallback:String->Void;
	public var loadCallback:Void->Void;

	override public function new(path:String, ?loop:Bool = false, ?smoothing:Bool = true, ?loadCallback:Void->Void, ?finishCallback:Void->Void,
			?errorCallback:String->Void) {
		super(0, 0, smoothing);
		this.loadCallback = loadCallback;
		this.finishCallback = finishCallback;
		this.errorCallback = errorCallback;
		init(path, loop);
	}

	function init(path:String, loop:Bool):Void {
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
			isLoaded = true;
			if (loadCallback != null)
				loadCallback();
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
