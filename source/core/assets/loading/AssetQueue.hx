package core.assets.loading;

import core.audio.Sound;

class AssetQueue {
	public var images(default, null):Array<String> = [];
	public var audio(default, null):Array<String> = [];

	var imageSet = new Map<String, Bool>();
	var audioSet = new Map<String, Bool>();
	var keepSet = new Map<String, Bool>();

	public function new() {}

	public function image(path:Null<String>, keep:Bool = false):Void {
		if (path == null)
			return;
		if (keep)
			keepSet.set(path, true);
		if (!imageSet.exists(path)) {
			imageSet.set(path, true);
			images.push(path);
		}
	}

	public function sound(path:Null<String>):Void {
		if (path == null)
			return;
		var abs = Paths.searchAbsolutePath(path);
		if (abs == null || Sound.isStreamable(abs))
			return;
		if (!audioSet.exists(abs) && !Sound.streamedCache.exists(abs)) {
			audioSet.set(abs, true);
			audio.push(abs);
		}
	}

	public inline function shouldKeep(path:String):Bool
		return keepSet.exists(path);

	public inline function isEmpty():Bool
		return images.length == 0 && audio.length == 0;
}