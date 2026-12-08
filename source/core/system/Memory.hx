package core.system;

import cpp.vm.Gc;
import sys.FileSystem;
import core.audio.Sound;
import core.assets.Library;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;

/**
 * Handles the caching, GPU VRAM uploading, and cleanup of textures and sounds,
 * as well as the retrieval of process RAM usage values.
 */
#if (cpp && windows)
@:cppInclude("windows.h")
@:cppInclude("psapi.h")
#elseif (cpp && mac)
@:cppInclude("mach/mach.h")
#end
@:nullSafety
class Memory {
	public static function getProcessMemoryMB():Float {
		#if (cpp && windows)
		var memUsage:Float = 0.0;
		untyped __cpp__('
            PROCESS_MEMORY_COUNTERS pmc;
            if (GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof(pmc))) {
                {0} = (double)pmc.WorkingSetSize;
            }
        ', memUsage);
		return memUsage;
		#elseif (cpp && mac)
		var memUsage:Float = 0.0;
		untyped __cpp__('
            mach_task_basic_info_data_t info;
            mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
            if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &count) == KERN_SUCCESS) {
                {0} = (double)info.resident_size;
            }
        ', memUsage);
		return memUsage;
		#else
		return openfl.system.System.totalMemory;
		#end
	}

	private static var cache = new Map<String, Dynamic>();
	private static var pathCache = new Map<String, String>();
	private static var persistentPathCache = new Map<String, String>();

	public static function isCached(path:String, ?type:String = 'image'):Bool {
		if (path == null || path == '')
			return false;
		var key:String = Paths.getPath(path, type) ?? path;
		if (cache.exists(key))
			return true;
		@:nullSafety(Off)
		if (FlxG.bitmap != null && FlxG.bitmap.checkCache(key))
			return true;
		return switch (type) {
			case 'sound' | 'music':
				openfl.utils.Assets.cache.hasSound(key);
			default:
				openfl.utils.Assets.cache.hasBitmapData(key);
		};
	}

	public static function cacheTexture(key:String, ?type:String = 'image'):Null<Dynamic> {
		return loadTexture(key, type ?? 'image', false);
	}

	public static function permanentCacheTexture(key:String, ?type:String = 'image'):Null<Dynamic> {
		return loadTexture(key, type ?? 'image', true);
	}

	private static function loadTexture(key:String, type:String, isPersistent:Bool):Null<Dynamic> {
		if (key == null || key == '')
			return null;

		var path = Paths.getPath(key, type) ?? key;
		if (cache.exists(path)) {
			var existing = cache.get(path);
			if (isPersistent)
				setPersist(existing, true);
			return existing;
		}

		var graphic = FlxG.bitmap.add(path, false, path);
		if (graphic == null)
			return null;

		graphic.persist = isPersistent;
		uploadToVRAM(graphic);

		cache.set(path, graphic);
		if (isPersistent)
			persistentPathCache.set(key, path);
		return graphic;
	}

	private static function setPersist(asset:Dynamic, value:Bool):Void {
		if (asset is FlxFramesCollection) {
			var fc:FlxFramesCollection = cast asset;
			if (fc.parent != null)
				fc.parent.persist = value;
		} else if (asset is flixel.graphics.FlxGraphic) {
			cast(asset, flixel.graphics.FlxGraphic).persist = value;
		}
	}

	public static function uploadToVRAM(graphic:Null<flixel.graphics.FlxGraphic>, disposeCPU:Bool = true):Null<flixel.graphics.FlxGraphic> {
		if (graphic == null || graphic.bitmap == null)
			return graphic;

		if (FlxG.stage != null && FlxG.stage.context3D != null) {
			@:privateAccess
			graphic.bitmap.getTexture(FlxG.stage.context3D);
			if (disposeCPU)
				graphic.bitmap.disposeImage();
		}
		return graphic;
	}

	@:access(core.assets.Library)
	public static function clearModCache():Void {
		var pathsToRemove = [
			for (k => v in pathCache)
				if (v != null && (v.startsWith(Library.modsFolder) || v.startsWith('${Library.baseFolder}/vslice/'))) k
		];
		for (trash in pathsToRemove)
			pathCache.remove(trash);

		var assetsToRemove = [
			for (k in cache.keys())
				if (k.startsWith(Library.modsFolder)) k
		];
		for (trashes in assetsToRemove) {
			var asset = cache.get(trashes);
			if (asset is flixel.graphics.frames.FlxFramesCollection) {
				@:nullSafety(Off)
				var fc = cast(asset, flixel.graphics.frames.FlxFramesCollection);
				fc.parent?.bitmap?.dispose();
				if (fc.parent != null)
					FlxG.bitmap.remove(fc.parent);
				fc.destroy();
			} else if (asset is flixel.graphics.FlxGraphic) {
				@:nullSafety(Off)
				var graphic = cast(asset, flixel.graphics.FlxGraphic);
				graphic.bitmap?.dispose();
				FlxG.bitmap.remove(graphic);
				graphic.destroy();
			}
			cache.remove(trashes);
		}
		persistentPathCache.clear();

		@:nullSafety(Off) funkinIE.menus.StoryMenuState.weeksCache = null;
		funkinIE.menus.FreeplayState.curSelected = 0;
		funkinIE.menus.FreeplayState.curDiff = 0;

		clearSoundCache();
	}

	public static function cacheAutoAsync(fileName:String, onComplete:Dynamic->Void):Void {
		var imagePath = Paths.getPath(fileName, 'image');
		if (imagePath == null) {
			var animFolder = Library.findLib('$fileName') ?? Library.findLib('images/$fileName');
			if (animFolder != null && FileSystem.exists('$animFolder/Animation.json')) {
				if (cache.exists(animFolder)) {
					if (onComplete != null)
						onComplete(cache.get(animFolder));
					return;
				}
				sys.thread.Thread.create(function() {
					haxe.MainLoop.runInMainThread(function() {
						var result:Dynamic = null;
						if (!cache.exists(animFolder)) {
							result = animate.FlxAnimateFrames.fromAnimate(animFolder);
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
					final text = InfiniteUtil.readText(atlasPath);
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
						uploadToVRAM(graphic);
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
										finalAsset = animate.FlxAnimateFrames.fromAnimate(folderPath);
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
		if (core.graphics.sprites.FunkinSprite.cacheOffsets != null)
			core.graphics.sprites.FunkinSprite.cacheOffsets.clear();
		core.graphics.sprites.FunkinSprite.clearMissingCaches();
		try {
			openfl.utils.Assets.cache.clear();
		} catch (e:Dynamic) {}
		openfl.system.System.gc();
	}

	public static function clearGlobalCache():Void {
		clearCache();
		clearSoundCache();
		clearGC();
	}

	public static function clearGC():Void {
		#if cpp
		Gc.run(true);
		Gc.compact();
		#end
	}

	@:access(core.audio.Sound)
	public static function clearSoundCache():Void {
		if (Sound.streamedCache != null) {
			for (snd in Sound.streamedCache) {
				@:privateAccess
				if (snd.__buffer != null) {
					snd.__buffer.dispose();
					@:nullSafety(Off) snd.__buffer = null;
				}
				snd.close();
			}
			Sound.streamedCache.clear();
		}
	}
}
