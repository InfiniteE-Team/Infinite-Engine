package core.system;

import cpp.vm.Gc;
import core.audio.Sound;
import core.assets.Library;
import core.util.SpriteUtil;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;
import openfl.utils.Assets;

/**
 * Handles the caching, GPU VRAM uploading, and cleanup of textures and sounds
 */
@:nullSafety
class Memory {
	private static var cache = new Map<String, Dynamic>();
	private static var pathCache = new Map<String, String>();
	private static var persistentPathCache = new Map<String, String>();

	private static var kept = new Map<String, Bool>();
	private static var done = new sys.thread.Deque<Void->Void>();
	private static var pumpHooked:Bool = false;

	private static var graphicCache = new Map<String, FlxGraphic>();

	// OGGs up to this size are decoded once and kept in memory (SFX), bigger ones (music, voices) are streamed.
	public static var soundCacheMaxBytes:Int = 512 * 1024;
	private static var soundSizes = new Map<String, Int>();
	public static var pumpBudgetMs:Float = 6.0;

	public static function keep(key:Null<String>):Void {
		if (key != null)
			kept.set(key, true);
	}

	public static function post(f:Void->Void):Void
		done.add(f);

	public static function hookPump():Void {
		if (pumpHooked)
			return;
		pumpHooked = true;
		FlxG.signals.preUpdate.add(() -> pump(pumpBudgetMs));
	}

	public static function shouldCacheSound(absPath:Null<String>):Bool {
		if (absPath == null)
			return false;
		if (Sound.streamedCache.exists(absPath))
			return true;
		var cached = soundSizes.get(absPath);
		var size:Int = if (cached != null) cached else {
			var sizes:Int = try sys.FileSystem.stat(absPath).size catch (_:Dynamic) 0x7fffffff;
			soundSizes.set(absPath, sizes);
			sizes;
		};
		return size <= soundCacheMaxBytes;
	}

	public static function getSound(path:Null<String>):Null<openfl.media.Sound> {
		if (path == null || path == '')
			return null;
		return getSoundAbs(Paths.searchAbsolutePath(path));
	}

	public static function getSoundAbs(abs:Null<String>):Null<openfl.media.Sound> {
		if (abs == null)
			return null;
		var cached = Sound.streamedCache.get(abs);
		if (cached != null)
			return cached;

		var small = shouldCacheSound(abs);
		var snd:Null<openfl.media.Sound> = null;
		try {
			if (Sound.isStreamable(abs) && !small) {
				snd = Sound.openStream(abs); // long file: streamed per play, nothing to cache
				if (snd != null)
					return snd;
			}
			var buffer = lime.media.AudioBuffer.fromFile(abs);
			if (buffer != null)
				snd = openfl.media.Sound.fromAudioBuffer(buffer);
		} catch (e:Dynamic) {
			Console.log('Memory.getSound: could not load "$abs": $e', true);
		}
		if (snd != null) {
			Sound.streamedCache.set(abs, snd);
			if (small)
				keep(abs);
		}
		return snd;
	}

	/**
	 * Decodes an image once and keeps it. Use it instead of `BitmapData.fromFile` / `FlxG.bitmap.add`.
	 * It does not touch `cache` on purpose: there `getAnimated` stores atlas frames under the same image path.
	 */
	public static function getGraphic(path:Null<String>, keepAlive:Bool = false):Null<FlxGraphic> {
		if (path == null || path == '')
			return null;
		var abs:String = Paths.image(path) ?? path;

		var owned = graphicCache.get(abs);
		if (owned != null && owned.bitmap != null) {
			if (keepAlive)
				keep(abs);
			return owned;
		}

		@:nullSafety(Off) {
			var hit:Null<Dynamic> = cache.get(abs);
			if (hit is FlxGraphic)
				return cast hit;
			if (hit is FlxFramesCollection)
				return cast(hit, FlxFramesCollection).parent;

			var existing = FlxG.bitmap.get(abs);
			if (existing != null)
				return existing;
		}

		if (!Paths.exists(abs))
			return null;
		var bmp = openfl.display.BitmapData.fromFile(abs);
		if (bmp == null)
			return null;
		var graphic = FlxGraphic.fromBitmapData(bmp, false, abs);
		if (graphic == null)
			return null;
		graphic.persist = true;
		uploadToVRAM(graphic);
		graphicCache.set(abs, graphic);
		if (keepAlive)
			keep(abs);
		return graphic;
	}

	public static function pump(budgetMs:Float):Void {
		var start = haxe.Timer.stamp();
		do {
			var f = done.pop(false);
			if (f == null)
				return;
			try {
				f();
			} catch (e:Dynamic) {
				Console.log('Memory.pump: $e', true);
			}
		} while ((haxe.Timer.stamp() - start) * 1000 < budgetMs);
	}

	private static function setPersist(asset:Dynamic, value:Bool):Void {
		if (asset is FlxFramesCollection) {
			var fc:FlxFramesCollection = cast asset;
			if (fc.parent != null)
				fc.parent.persist = value;
		} else if (asset is FlxGraphic) {
			cast(asset, FlxGraphic).persist = value;
		}
	}

	public static function uploadToVRAM(graphic:Null<FlxGraphic>, disposeCPU:Bool = true):Null<FlxGraphic> {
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
	public static function clearModCache(force:Bool = false):Void {
		var pathsToRemove = [
			for (k => v in pathCache)
				if (v == null
					|| v.startsWith(Library.modsFolder) #if V_SLICE_SUPPORT
						|| modding.vslice.VSliceUtil.ownsPath(v, Library.baseFolder) #end) k
		];
		for (trash in pathsToRemove)
			pathCache.remove(trash);

		var assetsToRemove = [
			for (k in cache.keys())
				if (k.startsWith(Library.modsFolder) && (force || !kept.exists(k))) k
		];
		for (trashes in assetsToRemove) {
			var asset = cache.get(trashes);
			if (asset is FlxFramesCollection) {
				@:nullSafety(Off)
				var fc = cast(asset, FlxFramesCollection);
				fc.parent?.bitmap?.dispose();
				if (fc.parent != null)
					FlxG.bitmap.remove(fc.parent);
				fc.destroy();
			} else if (asset is FlxGraphic) {
				@:nullSafety(Off)
				var graphic = cast(asset, FlxGraphic);
				graphic.bitmap?.dispose();
				FlxG.bitmap.remove(graphic);
				graphic.destroy();
			}
			cache.remove(trashes);
			kept.remove(trashes);
		}
		for (k in [
			for (k in graphicCache.keys())
				if (k.startsWith(Library.modsFolder) && (force || !kept.exists(k))) k
		]) {
			var g = graphicCache.get(k);
			graphicCache.remove(k);
			kept.remove(k);
			@:nullSafety(Off)
			if (g != null) {
				g.bitmap?.dispose();
				FlxG.bitmap.remove(g);
				g.destroy();
			}
		}
		soundSizes.clear();
		persistentPathCache.clear();

		@:nullSafety(Off) funkinIE.menus.StoryMenuState.weeksCache = null;
		funkinIE.menus.FreeplayState.curSelected = 0;
		funkinIE.menus.FreeplayState.curDiff = 0;

		clearSoundCache(force);
	}

	public static function cacheAutoAsync(fileName:String, onComplete:Dynamic->Void, keepAlive:Bool = false):Void {
		hookPump();
		var imagePath = Paths.image(fileName);
		if (imagePath == null) {
			var animFolder = Library.findLib('$fileName') ?? Library.findLib('images/$fileName');
			if (animFolder != null && Paths.exists('$animFolder/Animation.json')) {
				if (keepAlive)
					keep(animFolder);
				if (cache.exists(animFolder)) {
					if (onComplete != null)
						onComplete(cache.get(animFolder));
					return;
				}
				// there is nothing to do off the main thread here, so no thread: just spread it over frames
				post(function() {
					var result:Dynamic = null;
					if (!cache.exists(animFolder)) {
						result = animate.FlxAnimateFrames.fromAnimate(animFolder);
						if (result != null)
							cache.set(animFolder, result);
					}
					if (onComplete != null)
						onComplete(cache.get(animFolder) ?? result);
				});
				return;
			}
			if (onComplete != null)
				onComplete(null);
			return;
		}

		if (keepAlive)
			keep(imagePath);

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
			if (animFolder != null && Paths.exists('$animFolder/Animation.json')) {
				formatDetected = "animate";
				folderPath = animFolder;
			} else {
				for (kind in [["sparrow", ".xml"], ["json", ".json"], ["pack", ".txt"]]) {
					final found = Library.findLib('$fileName${kind[1]}') ?? Library.findLib('images/$fileName${kind[1]}');
					if (found != null && (kind[0] != "json" || SpriteUtil.isAtlasJson(found))) {
						atlasPath = found;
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

			post(function() {
				var finalAsset:Null<Dynamic> = null;
				if (img != null && !cache.exists(imagePath)) {
					try {
						var bmp = openfl.display.BitmapData.fromImage(img);
						var graphic = FlxGraphic.fromBitmapData(bmp, false, imagePath);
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

	/**
	 * @param includeKept also drops what the preloader pinned with `keep()`. Only for exiting, hot reload or changing mods.
	 */
	public static function clearCache(includeKept:Bool = false):Void {
		var drop:Array<String> = [for (k in cache.keys()) if (includeKept || !kept.exists(k)) k];
		for (key in drop) {
			var asset:Null<Dynamic> = cache.get(key);
			cache.remove(key);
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
			} else if (asset is FlxGraphic) {
				var rawAsset:Null<Dynamic> = asset;
				var graphic:Null<FlxGraphic> = rawAsset == null ? null : cast rawAsset;
				@:nullSafety(Off)
				if (graphic != null && FlxG.bitmap.checkCache(graphic.key)) {
					graphic.persist = false;
					graphic.destroyOnNoUse = true;
					FlxG.bitmap.remove(graphic);
				}
			}
		}
		for (k in [for (k in graphicCache.keys()) if (includeKept || !kept.exists(k)) k]) {
			var g = graphicCache.get(k);
			graphicCache.remove(k);
			@:nullSafety(Off)
			if (g != null && FlxG.bitmap.checkCache(g.key)) {
				g.persist = false;
				g.destroyOnNoUse = true;
				FlxG.bitmap.remove(g);
			}
		}
		if (includeKept) {
			kept.clear();
			pathCache.clear();
		}
		if (core.graphics.sprites.FunkinSprite.cacheOffsets != null)
			core.graphics.sprites.FunkinSprite.cacheOffsets.clear();
		core.graphics.sprites.FunkinSprite.clearMissingCaches();
		try {
			Assets.cache.clear();
		} catch (e:Dynamic) {}
		openfl.system.System.gc();
	}

	/**
	 * Remove from the cache only the items that originated from the files that have changed. 
	 * Destroy textures: call this when no state is using them anymore.
	 */
	public static function evict(changed:Array<String>):Void {
		pathCache.clear();
		persistentPathCache.clear();

		var files:Array<String> = [for (file in changed) normalizePath(file)];

		for (key in [for (k in cache.keys()) if (comesFrom(k, files)) k]) {
			var asset:Null<Dynamic> = cache.get(key);
			cache.remove(key);
			kept.remove(key);
			@:nullSafety(Off)
			if (asset is FlxFramesCollection) {
				var frames:FlxFramesCollection = cast asset;
				if (frames.parent != null)
					FlxG.bitmap.remove(frames.parent);
			} else if (asset is FlxGraphic)
				FlxG.bitmap.remove(cast asset);
		}

		for (key in [for (k in graphicCache.keys()) if (comesFrom(k, files)) k]) {
			var graphic = graphicCache.get(key);
			graphicCache.remove(key);
			kept.remove(key);
			@:nullSafety(Off)
			if (graphic != null)
				FlxG.bitmap.remove(graphic);
		}

		for (key in [for (k in Sound.streamedCache.keys()) if (comesFrom(k, files)) k]) {
			Sound.streamedCache.remove(key);
			kept.remove(key);
		}

		for (file in changed)
			FlxG.bitmap.removeByKey(file);

		soundSizes.clear();
		core.schema.data.game.objects.NoteSkinData.NoteSkinDataConfig.clearCache();

		if (core.graphics.sprites.FunkinSprite.cacheOffsets != null)
			core.graphics.sprites.FunkinSprite.cacheOffsets.clear();
		core.graphics.sprites.FunkinSprite.clearMissingCaches();
		try {
			Assets.cache.clear();
		} catch (e:Dynamic) {}
	}

	static function normalizePath(path:String):String
		return haxe.io.Path.normalize(sys.FileSystem.absolutePath(path));

	static function comesFrom(key:String, files:Array<String>):Bool {
		var abs:String = normalizePath(key);
		var stem:String = haxe.io.Path.withoutExtension(abs);
		for (file in files) {
			if (file == abs || haxe.io.Path.directory(file) == abs || haxe.io.Path.withoutExtension(file) == stem)
				return true;
		}
		return false;
	}

	public static function clearGlobalCache(includeKept:Bool = false):Void {
		clearCache(includeKept);
		clearSoundCache(includeKept);
		clearGC();
	}

	public static function clearGC():Void {
		#if cpp
		Gc.run(true);
		Gc.compact();
		#end
	}

	@:access(core.audio.Sound)
	public static function clearSoundCache(includeKept:Bool = false):Void {
		if (Sound.streamedCache != null) {
			var drop:Array<String> = [for (k in Sound.streamedCache.keys()) if (includeKept || !kept.exists(k)) k];
			for (key in drop) {
				var snd = Sound.streamedCache.get(key);
				Sound.streamedCache.remove(key);
				if (snd == null)
					continue;
				@:privateAccess
				if (snd.__buffer != null) {
					snd.__buffer.dispose();
					@:nullSafety(Off) snd.__buffer = null;
				}
				snd.close();
			}
		}
	}
}
