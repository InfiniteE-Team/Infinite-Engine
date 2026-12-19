package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import core.system.Memory;
import openfl.utils.Assets;
import core.util.SpriteUtil;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
#if V_SLICE_SUPPORT
import modding.vslice.VSlicePaths;
#end
import flixel.graphics.frames.FlxFramesCollection;

@:nullSafety
class Paths {
	public static var currentSong:String = "";

	public static function getPath(path:String, ?type:core.schema.enums.AssetType = DEFAULT):Dynamic {
		try {
			return switch (type) {
				case DATA:
					Library.findLib(path) ?? Library.findLib('data/' + path);
				case JSON:
					Library.findLib(path + '.json');
				case FONT:
					Library.findLib("general/fonts/" + path);
				case IMAGE:
					Library.findLib(path + '.png') ?? Library.findLib('images/' + path + '.png');
				case SOUND, MUSIC:
					Library.findLib(path + '.ogg');
				case VIDEOS:
					Library.findLib("general/videos/" + path + '.mp4');
				case SONG_AUDIO:
					var songName = funkinIE.game.PlayState.instance?.songFolder ?? currentSong;
					Library.findLib('game/songs/$songName/audio/$path.ogg') ?? Library.findLib('songs/$songName/$path.ogg');
				case ANIMATED:
					getAnimated(path);
				case XML:
					Library.findLib(path + '.xml');
				case SONG_SCRIPT:
					var songName = funkinIE.game.PlayState.instance?.songFolder ?? currentSong;
					Library.findLib('songs/$songName/scripts/$path.hx');
				case SHADERS:
					Library.findLib('general/shaders/$path.frag') #if V_SLICE_SUPPORT ?? VSlicePaths.rel('shadersNew',
						['path' => path]) ?? VSlicePaths.rel('shaders', ['path' => path]) #end;
				// scripting
				case STATES:
					Library.findLib(resolveScript('source/states/$path'));
				case SUBSTATES:
					Library.findLib(resolveScript('source/substates/$path'));
				case TYPEDEFS:
					Library.findLib(resolveScript('source/typedefs/$path'));
				case SCRIPT:
					Library.findLib(resolveScript(path));
				default:
					Library.findLib(path);
			}
		} catch (e:Dynamic) {
			Console.log('Paths: "$path" not found: $e', true);
			return null;
		}
	}

	/**
	 * This determines whether or not a file exists
	 * @param path File path
	 * @return Whether or not the file exists
	 */
	public static function exists(path:Null<String>):Bool {
		if (path == null || StringTools.trim(path) == "")
			return false;
		try {
			if (Assets.exists(path))
				return true;
			if (FileSystem.exists(Path.normalize(path)))
				return true;
		} catch (e:Dynamic) {
			return false;
		}
		return false;
	}

	public static function searchAbsolutePath(path:String):Null<String> {
		if (path == null || StringTools.trim(path) == "")
			return null;
		try {
			final resolvedPath = Assets.exists(path) ? Assets.getPath(path) : path;
			if (resolvedPath != null && FileSystem.exists(resolvedPath))
				return Path.normalize(FileSystem.absolutePath(path));
		} catch (e:Dynamic) {
			return null;
		}
		return null;
	}

	public static function resolveScript(path:Null<String>):String {
		var extensions = ['.hx', '.hxc'];
		var skipHxc = #if V_SLICE_SUPPORT modding.vslice.VSliceUtil.active()?.skipsHxc() ?? #end false;
		for (ext in extensions) {
			if (skipHxc && ext == '.hxc')
				continue;
			if (exists(Library.findLib('$path$ext')))
				return path + ext;
		}
		return path + '.hx';
	}

	public static function getAnimated(path:Null<String>):Dynamic {
		if (path == null || StringTools.trim(path) == "")
			return null;

		final source = SpriteUtil.resolveAnimatedSource(path);
		if (source == null)
			return null;

		final cacheKey:String = switch (source) {
			case Animate(folder):
				folder;
			case Sparrow(img, _) | LibGDX(img, _) | Texture_PACKER(img, _) | Static_IMAGE(img):
				img;
		};
		@:privateAccess
		if (Memory.cache.exists(cacheKey))
			return Memory.cache.get(cacheKey);

		// This prevents null-safety from throwing errors during compilation
		switch (source) {
			case Animate(folder):
				final anim = animate.FlxAnimateFrames.fromAnimate(folder);
				if (anim != null) {
					if (anim.parent != null && anim.parent.bitmap != null && !anim.parent.persist) {
						anim.parent.persist = true;
						Memory.uploadToVRAM(anim.parent);
					}
					@:privateAccess Memory.cache.set(cacheKey, anim);
				}
				return anim;
			default:
		}

		var graphic:Null<FlxGraphic> = FlxG.bitmap.get(cacheKey);
		if (graphic == null) {
			final bmp = openfl.display.BitmapData.fromFile(cacheKey);
			if (bmp == null)
				return null;

			graphic = FlxGraphic.fromBitmapData(bmp, false, cacheKey);
			if (graphic == null)
				return null;

			graphic.persist = true;
			Memory.uploadToVRAM(graphic);
		}

		final result:Null<Dynamic> = switch (source) {
			case Sparrow(_, xml):
				FlxAtlasFrames.fromSparrow(graphic, InfiniteUtil.readText(xml));
			case LibGDX(_, txt):
				FlxAtlasFrames.fromLibGdx(graphic, InfiniteUtil.readText(txt));
			case Texture_PACKER(_, json):
				FlxAtlasFrames.fromTexturePackerJson(graphic, InfiniteUtil.readText(json));
			case Static_IMAGE(_):
				graphic;
			case Animate(_):
				null;
		};

		if (result != null)
			@:privateAccess Memory.cache.set(cacheKey, result);

		return result;
	}
}
