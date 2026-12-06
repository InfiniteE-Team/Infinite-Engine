package core.assets;

import sys.FileSystem;
import game.PlayState;
import animate.FlxAnimateFrames;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;

@:nullSafety
class Paths {
	private static var pathCache = new Map<String, String>();
	private static var persistentPathCache = new Map<String, String>();
	private static var cache = new Map<String, Dynamic>();
	public static var currentSong:String = "";

	public static function getPath(fileName:String, ?type:core.enums.AssetType = DEFAULT):Dynamic {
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
					var songName = PlayState.instance?.songFolder ?? currentSong;
					Library.findLib('game/songs/$songName/audio/$fileName.ogg') ?? Library.findLib('songs/$songName/$fileName.ogg');
				case ANIMATED:
					getAnimated(fileName);
				case XML:
					Library.findLib(fileName + '.xml');
				case ASTC:
					Library.findLib(fileName + '.astc');
				case SONG_SCRIPT:
					var songName = PlayState.instance?.songFolder ?? currentSong;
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

	// fix BOM, invisible caracter - JloorDev
	public static function readText(path:String):String {
		if (!FileSystem.exists(path))
			return "";
		var text = sys.io.File.getContent(path);
		if (text.length > 0 && text.charCodeAt(0) == 0xFEFF)
			text = text.substr(1);
		return text;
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

		if (cache.exists(cacheKey))
			return cache.get(cacheKey);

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
			result = FlxAnimateFrames.fromAnimate(folder);
		} else {
			tryLib('.xml', (g, p) -> FlxAtlasFrames.fromSparrow(g, readText(p)))
			|| tryLib('.txt', (g, p) -> FlxAtlasFrames.fromLibGdx(g, readText(p)))
			|| tryLib('.json', (g, p) -> {
				var content = readText(p);
				var parsed:Dynamic = try haxe.Json.parse(content) catch (_:Dynamic) null;
				if (parsed == null || (Reflect.field(parsed, 'frames') == null && Reflect.field(parsed, 'textures') == null))
					return null;
				return FlxAtlasFrames.fromTexturePackerJson(g, content);
			})
			|| (result = graphic) != null;
		}

		if (result != null)
			cache.set(cacheKey, result);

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

	public static function cacheAutoAsync(fileName:String, onComplete:Dynamic->Void):Void {
		var imagePath = getPath(fileName, 'image');
		if (imagePath == null) {
			var animFolder = Library.findLib('$fileName') ?? Library.findLib('images/$fileName');
			if (animFolder != null && sys.FileSystem.exists('$animFolder/Animation.json')) {
				if (cache.exists(animFolder)) {
					if (onComplete != null) onComplete(cache.get(animFolder));
					return;
				}
				sys.thread.Thread.create(function() {
					haxe.MainLoop.runInMainThread(function() {
						var result:Dynamic = null;
						if (!cache.exists(animFolder)) {
							result = FlxAnimateFrames.fromAnimate(animFolder);
							if (result != null)
								cache.set(animFolder, result);
						}
						if (onComplete != null)
							onComplete(cache.get(animFolder) ?? result);
					});
				});
				return;
			}
			if (onComplete != null)
				onComplete(null);
			return;
		}

		if (cache.exists(imagePath)) {
			if (onComplete != null)
				onComplete(cache.get(imagePath));
			return;
		}

		var formatDetected = "image";
		var folderPath:Null<String> = null;
		var atlasPath:Null<String> = null;

		// CPU / RAM
		sys.thread.Thread.create(function() {
			var animFolder = Library.findLib('$fileName') ?? Library.findLib('images/$fileName');
			if (animFolder != null && FileSystem.exists('$animFolder/Animation.json')) {
				formatDetected = "animate";
				folderPath = animFolder;
			} else {
				for (kind in [["sparrow", ".xml"], ["json", ".json"], ["pack", ".txt"]]) {
					atlasPath = Library.findLib('$fileName${kind[1]}') ?? Library.findLib('images/$fileName${kind[1]}');
					if (atlasPath != null) {
						formatDetected = kind[0];
						break;
					}
				}
			}

			var rawData:Null<String> = null;
			var img:Null<lime.graphics.Image> = null;
			try {
				final loaded = lime.graphics.Image.fromFile(imagePath);
				img = loaded;
			} catch (e:Dynamic) {
				Console.log('cacheAutoAsync: could not decode "$imagePath": $e', true);
			}
			try {
				if (atlasPath != null) {
					final text = readText(atlasPath);
					rawData = text;
				}
			} catch (e:Dynamic) {}

			haxe.MainLoop.runInMainThread(function() {
				var finalAsset:Null<Dynamic> = null;
				if (img != null && !cache.exists(imagePath)) {
					try {
						var bmp = openfl.display.BitmapData.fromImage(img);
						var graphic = flixel.graphics.FlxGraphic.fromBitmapData(bmp, false, imagePath);
						graphic.persist = true;
						@:privateAccess
						graphic.bitmap.getTexture(FlxG.stage.context3D);
						graphic.bitmap.disposeImage();
						if (img != null) {
							final i = img;
							@:nullSafety(Off)
							i.buffer = null;
						}
						img = null;

						try {
							switch (formatDetected) {
								case "animate":
									if (folderPath != null)
										finalAsset = FlxAnimateFrames.fromAnimate(folderPath);
								case "sparrow":
									finalAsset = FlxAtlasFrames.fromSparrow(graphic, rawData ?? "");
								case "json":
									finalAsset = FlxAtlasFrames.fromTexturePackerJson(graphic, rawData ?? "");
								case "pack":
									finalAsset = FlxAtlasFrames.fromLibGdx(graphic, rawData ?? "");
								default:
									finalAsset = graphic;
							}
						} catch (e:Dynamic) {
							Console.log('cacheAutoAsync: Failed to parse atlas for "$fileName" ($formatDetected): $e', true);
							finalAsset = graphic;
						}

						if ((finalAsset is FlxFramesCollection)) {
							var fc:FlxFramesCollection = cast finalAsset;
							if (fc.parent != null)
								fc.parent.persist = true;
						}

						if (finalAsset != null)
							cache.set(imagePath, finalAsset);
					} catch (e:Dynamic) {
						Console.log('cacheAutoAsync: could not upload "$imagePath": $e', true);
					}
				} else if (img != null) {
					final i = img;
					@:nullSafety(Off)
					i.buffer = null;
				}
				img = null;
				if (onComplete != null) {
					onComplete(cache.get(imagePath) ?? finalAsset);
				}
			});
		});
	}

	public static function clearCache():Void {
		for (_ => asset in (cache : Map<String, Null<Dynamic>>)) {
			if (asset is FlxFramesCollection) {
				var rawAsset:Null<Dynamic> = asset;
				var frames:Null<FlxFramesCollection> = rawAsset == null ? null : cast rawAsset;
				if (frames != null && frames.parent != null) {
					@:nullSafety(Off)
					if (FlxG.bitmap.checkCache(frames.parent.key)) {
						frames.parent.persist = false;
						frames.parent.destroyOnNoUse = true;
						FlxG.bitmap.remove(frames.parent);
						frames.destroy();
					}
				}
			} else if (asset is flixel.graphics.FlxGraphic) {
				var rawAsset:Null<Dynamic> = asset;
				var graphic:Null<flixel.graphics.FlxGraphic> = rawAsset == null ? null : cast rawAsset;
				@:nullSafety(Off)
				if (graphic != null && FlxG.bitmap.checkCache(graphic.key)) {
					graphic.persist = false;
					graphic.destroyOnNoUse = true;
					FlxG.bitmap.remove(graphic);
				}
			}
		}
		cache.clear();
		pathCache.clear();
		if (FunkinSprite.cacheOffsets != null)
			FunkinSprite.cacheOffsets.clear();
		FunkinSprite.clearMissingCaches();
		try {
			openfl.utils.Assets.cache.clear();
		} catch (e:Dynamic) {}
		openfl.system.System.gc();
	}
}
