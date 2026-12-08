package core.assets;

import sys.FileSystem;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;

@:nullSafety
class Paths {
	public static var currentSong:String = "";

	public static function getPath(fileName:String, ?type:core.schema.enums.AssetType = DEFAULT):Dynamic {
		try {
			return switch (type) {
				case DATA:
					Library.findLib(fileName) ?? Library.findLib('data/' + fileName);
				case JSON:
					Library.findLib(fileName + '.json');
				case FONT:
					Library.findLib("general/fonts/" + fileName);
				case IMAGE:
					Library.findLib(fileName + '.png') ?? Library.findLib('images/' + fileName + '.png');
				case SOUND, MUSIC:
					Library.findLib(fileName + '.ogg');
				case VIDEOS:
					Library.findLib("general/videos/" + fileName + '.mp4');
				case SONG_AUDIO:
					var songName = funkinIE.game.PlayState.instance?.songFolder ?? currentSong;
					Library.findLib('game/songs/$songName/audio/$fileName.ogg') ?? Library.findLib('songs/$songName/$fileName.ogg');
				case ANIMATED:
					getAnimated(fileName);
				case XML:
					Library.findLib(fileName + '.xml');
				case ASTC:
					Library.findLib(fileName + '.astc');
				case SONG_SCRIPT:
					var songName = funkinIE.game.PlayState.instance?.songFolder ?? currentSong;
					Library.findLib('songs/$songName/scripts/$fileName.hx');
				case SHADERS:
					Library.findLib('general/shaders/$fileName.frag') ?? Library.findLib('shaders/$fileName.frag');
				// scripting
				case STATES:
					Library.findLib(resolveScript('source/states/$fileName'));
				case SUBSTATES:
					Library.findLib(resolveScript('source/substates/$fileName'));
				case TYPEDEFS:
					Library.findLib(resolveScript('source/typedefs/$fileName'));
				case SCRIPT:
					Library.findLib(resolveScript(fileName));
				default:
					Library.findLib(fileName);
			}
		} catch (e:Dynamic) {
			Console.log('Paths: "$fileName" not found: $e', true);
			return null;
		}
	}

	public static function exists(fileName:String):Bool {
		return FileSystem.exists(getPath(fileName, DEFAULT));
	}

	public static function resolveScript(fileName:String):String {
		var extensions = ['.hx', #if LUA_ALLOWED '.lua', #end '.hxc'];
		var roots = [Library.baseFolder];
		if (modding.mods.ModsRegistry.onMod && modding.mods.ModsRegistry.currentMod != null && modding.mods.ModsRegistry.currentMod != '')
			roots.unshift('${Library.modsFolder}/${modding.mods.ModsRegistry.currentMod}');
		var skipHxc = modding.vslice.VSlice.isActive();
		for (root in roots) {
			for (ext in extensions) {
				if (skipHxc && ext == '.hxc')
					continue;
				if (FileSystem.exists('$root/$fileName$ext'))
					return fileName + ext;
			}
		}
		return fileName + '.hx';
	}

	public static function getAnimated(fileName:String):Dynamic {
		final assetPath:String = Paths.getPath(fileName, 'image') ?? Paths.getPath(fileName, 'astc');
		final cacheKey = assetPath ?? fileName;
		@:privateAccess
		if (core.system.Memory.cache.exists(cacheKey))
			return core.system.Memory.cache.get(cacheKey);

		var result:Null<Dynamic> = null;

		var graphic:Null<flixel.graphics.FlxGraphic> = null;
		if (assetPath != null) {
			graphic = FlxG.bitmap.get(cacheKey);
			if (graphic == null) {
				var bmp = openfl.display.BitmapData.fromFile(assetPath);
				graphic = flixel.graphics.FlxGraphic.fromBitmapData(bmp, false, cacheKey);
				graphic.persist = true;

				@:privateAccess
				graphic.bitmap.getTexture(FlxG.stage.context3D);
				graphic.bitmap.disposeImage();
			}
		}

		inline function tryLib(ext:String, build:flixel.graphics.FlxGraphic->String->Dynamic):Bool {
			var path = Library.findLib('$fileName$ext') ?? Library.findLib('images/$fileName$ext');
			if (path != null && graphic != null) {
				result = build(graphic, path);
				return result != null;
			}
			return false;
		}

		final folder = Library.findLib('$fileName') ?? Library.findLib('images/$fileName');
		if (folder != null && FileSystem.exists('$folder/Animation.json')) {
			result = animate.FlxAnimateFrames.fromAnimate(folder);
		} else {
			tryLib('.xml', (g, p) -> FlxAtlasFrames.fromSparrow(g, InfiniteUtil.readText(p)))
			|| tryLib('.txt', (g, p) -> FlxAtlasFrames.fromLibGdx(g, InfiniteUtil.readText(p)))
			|| tryLib('.json', (g, p) -> {
				var content = InfiniteUtil.readText(p);
				var parsed:Dynamic = try haxe.Json.parse(content) catch (_:Dynamic) null;
				if (parsed == null || (Reflect.field(parsed, 'frames') == null && Reflect.field(parsed, 'textures') == null))
					return null;
				return FlxAtlasFrames.fromTexturePackerJson(g, content);
			})
			|| (result = graphic) != null;
		}

		if (result != null)
			@:privateAccess core.system.Memory.cache.set(cacheKey, result);

		if ((result is FlxFramesCollection)) {
			var fc:FlxFramesCollection = cast result;
			if (fc.parent != null && fc.parent.bitmap != null) {
				fc.parent.persist = true;
				@:privateAccess
				fc.parent.bitmap.getTexture(FlxG.stage.context3D);
				fc.parent.bitmap.disposeImage();
			}
		}

		return result;
	}
}
