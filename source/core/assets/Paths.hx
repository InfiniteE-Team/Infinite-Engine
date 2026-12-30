package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import core.system.Memory;
import openfl.utils.Assets;
import core.util.SpriteUtil;
import flixel.graphics.FlxGraphic;
import core.schema.enums.AssetType;
import flixel.graphics.frames.FlxAtlasFrames;
#if V_SLICE_SUPPORT
import modding.vslice.VSlicePaths;
#end

@:nullSafety
class Paths {
	public static var currentSong:String = "";

	static inline function song():String
		return funkinIE.game.PlayState.instance?.songFolder ?? currentSong;

	static function resolve<T>(label:String, finder:() -> Null<T>):Null<T> {
		try {
			return finder();
		} catch (e:haxe.Exception) {
			Console.log('Paths: "$label" not found: ${e.message}', true);
			return null;
		}
	}

	public static function raw(path:String):Null<String>
		return resolve(path, () -> Library.findLib(path));

	public static function data(path:String):Null<String>
		return resolve(path, () -> Library.findLib(path) ?? Library.findLib('data/' + path));

	public static function json(path:String):Null<String>
		return resolve(path, () -> Library.findLib(path + '.json'));

	public static function font(path:String):Null<String>
		return resolve(path, () -> Library.findLib("general/fonts/" + path));

	public static function image(path:String):Null<String>
		return resolve(path, () -> Library.findLib(path + '.png') ?? Library.findLib('images/' + path + '.png'));

	public static function animated(path:String):Dynamic
		return getAnimated(path);

	public static function sound(path:String):Null<String>
		return resolve(path, () -> Library.findLib(path + '.ogg'));

	public static function music(path:String):Null<String>
		return sound(path);

	public static function video(path:String):Null<String>
		return resolve(path, () -> Library.findLib("general/videos/" + path + '.mp4'));

	public static function songAudio(path:String):Null<String>
		return resolve(path, () -> Library.findLib('game/songs/${song()}/audio/$path.ogg') ?? Library.findLib('songs/${song()}/$path.ogg'));

	public static function xml(path:String):Null<String>
		return resolve(path, () -> Library.findLib(path + '.xml'));

	public static function shader(path:String):Null<String> {
		return resolve(path, () -> {
			return
				Library.findLib('general/shaders/$path') ?? Library.findLib('general/shaders/$path.frag') #if V_SLICE_SUPPORT ?? VSlicePaths.rel('shadersNew',
					['path' => path]) ?? VSlicePaths.rel('shaders', ['path' => path]) #end;
		});
	}

	public static function stateScript(path:String):Null<String>
		return script(path, STATES);

	public static function substateScript(path:String):Null<String>
		return script(path, SUBSTATES);

	public static function script(path:String, ?type:Null<AssetType>):Null<String> {
		final resolvedType:AssetType = type ?? SCRIPT;
		final folder:Null<String> = resolvedType.scriptFolder();
		final fullPath:String = (folder == null || folder == "") ? path : '$folder/$path';
		return resolve(fullPath, () -> Library.findLib(resolveScript(fullPath)));
	}

	// fix BOM, invisible caracter - JloorDev
	public static function readText(path:String):String {
		if (!exists(path))
			return "";
		var text = sys.io.File.getContent(path);
		if (text.length > 0 && text.charCodeAt(0) == 0xFEFF)
			text = text.substr(1);
		return text;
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
			return Assets.exists(path) || FileSystem.exists(Path.normalize(path));
		} catch (e:haxe.Exception)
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
		if (exists(Library.findLib('$path.hx')))
			return '$path.hx';
		var skipHxc = #if V_SLICE_SUPPORT modding.vslice.VSliceUtil.active()?.skipsHxc() ?? #end
		false;

		if (!skipHxc && exists(Library.findLib('$path.hxc')))
			return '$path.hxc';

		return exists(Library.findLib('$path.lua')) ? '$path.lua' : '$path.hx';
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
				FlxAtlasFrames.fromSparrow(graphic, Paths.readText(xml));
			case LibGDX(_, txt):
				FlxAtlasFrames.fromLibGdx(graphic, Paths.readText(txt));
			case Texture_PACKER(_, json):
				FlxAtlasFrames.fromTexturePackerJson(graphic, Paths.readText(json));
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
