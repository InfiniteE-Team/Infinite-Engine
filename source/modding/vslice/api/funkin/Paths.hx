package funkin;

import core.assets.Library;
import core.system.Memory;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;

class Paths {
	public static function getSparrowAtlas(key:String, ?library:String):FlxAtlasFrames {
		var frames:Dynamic = core.assets.Paths.getAnimated(key);
		return Std.isOfType(frames, FlxAtlasFrames) ? frames : null;
	}

	public static function image(key:String, ?library:String):FlxGraphic {
		var path:String = core.assets.Paths.getPath(key, 'image');
		if (path == null)
			return null;
		return Memory.getGraphic(path);
	}

	public static function sound(key:String, ?library:String):Dynamic
		return fileSound(core.assets.Paths.getPath(key, 'sound'));

	public static function soundRandom(key:String, min:Int, max:Int, ?library:String):Dynamic
		return sound(key + FlxG.random.int(min, max), library);

	public static function music(key:String, ?library:String):Dynamic
		return fileSound(core.assets.Paths.getPath(key, 'music'));

	public static function font(key:String):String
		return Library.findLib('fonts/$key') ?? key;

	public static function animateAtlas(key:String, ?library:String):Null<String> {
		var json = Library.findLib('images/$key/Animation.json');
		return json != null ? haxe.io.Path.directory(json) : null;
	}

	// Compatibility for V-slice mods that use it
	public static function video(key:String, ?library:String):String
		return videos(key, library);

	public static function videos(key:String, ?library:String):String {
		var path = Library.findLib('videos/videos/$key.mp4') ?? Library.findLib('videos/$key.mp4');
		return path != null ? sys.FileSystem.fullPath(path) : 'videos/$key.mp4';
	}

	static function fileSound(path:String):Dynamic {
		if (path == null || openfl.utils.Assets.exists(path))
			return path;
		var loaded = Memory.getSound(path);
		return loaded != null ? loaded : path;
	}

	public static function frag(key:String):String
		return core.assets.Paths.getPath(key, 'shaders') ?? '';

	public static function findImages(lib:Null<String>, key:String, ext:String):Null<String> {
		if (lib != null && lib != '') {
			var hit = Library.findLib('$lib/$key$ext') ?? Library.findLib('$lib/images/$key$ext');
			if (hit != null)
				return hit;
		}
		return Library.findLib('$key$ext') ?? Library.findLib('images/$key$ext');
	}
}
