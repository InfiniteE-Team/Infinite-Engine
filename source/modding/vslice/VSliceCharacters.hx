package modding.vslice;

import core.assets.Library;
import core.schema.data.game.objects.CharacterData;
import core.schema.data.extensions.SpriteData.ObjectData;
import core.schema.data.extensions.SpriteData.AnimData;
import modding.vslice.VSlice.*;

class VSliceCharacters {
	public static function readCharacter(path:String):Null<CharacterData> {
		var raw:Dynamic = FormatJson.readJson(path);
		if (raw == null || raw.render != null || raw.assetPath == null || raw.animations == null)
			return raw;
		var id = haxe.io.Path.withoutExtension(path);
		var dataDir = ~/(game\/|gameplay\/|vslice\/)?characters\//;

		id = dataDir.match(id) ? dataDir.matchedRight() : haxe.io.Path.withoutDirectory(id);
		if (id.indexOf('/') >= 0)
			id = haxe.io.Path.withoutDirectory(id);

		for (key in ['characterNew', 'character', 'characterBase'])
			raw = applyMerge(VSlicePaths.rel(key, ['id' => id]), raw);

		var main = stripLibrary(raw.assetPath);
		// base game characters are in images/game here - JloorDev
		if (!hasAtlas(main) && hasAtlas('game/$main'))
			raw.assetPath = main = 'game/$main';
		if (!hasAtlas(main)) {
			var fallback = haxe.io.Path.withoutDirectory(path).startsWith('gf') ? 'gf' : 'bf';
			Console.log('V-Slice: ${haxe.io.Path.withoutDirectory(path)} needs "$main" from the base game, using the engine $fallback', true);
			return FormatJson.readJson('${Library.baseFolder}/game/characters/$fallback/$fallback.json');
		}
		return convertCharacter(raw, id);
	}

	static function convertCharacter(raw:Dynamic, id:String):CharacterData {
		var scale:Float = raw.scale ?? 1.0;
		var isPixel:Bool = raw.isPixel == true;
		var global:Dynamic = raw.offsets;
		var rootFlip:Bool = raw.flipX == true;

		var main = stripLibrary(raw.assetPath);
		var atlases = new Map<String, String>();
		var others:Array<String> = [];
		for (a in (raw.animations : Array<Dynamic>))
			if (a.assetPath != null && !others.contains(stripLibrary(a.assetPath)))
				others.push(stripLibrary(a.assetPath));

		var anims:Array<AnimData> = [];
		for (a in (raw.animations : Array<Dynamic>)) {
			var o:Dynamic = a.offsets;
			var indices:Array<Int> = a.frameIndices;
			var anim:AnimData = {
				name: a.name,
				prefix: a.prefix,
				indices: indices != null && indices.length > 0 ? indices : null,
				offsets: [-(num(o, 0) - num(global, 0)) * scale, -(num(o, 1) - num(global, 1)) * scale],
				looped: a.looped == true,
				framerate: a.frameRate ?? 24
			};
			// V-Slice combines the animation flip with the sprite flip
			if (a.flipX != null)
				anim.flipX = (a.flipX == true) != rootFlip;
			if (a.flipY != null)
				anim.flipY = a.flipY == true;
			if (a.assetPath != null)
				anim.filePath = stripLibrary(a.assetPath);
			else if (others.length > 0 && !atlasHas(atlases, main, a.prefix)) {
				// V-Slice looks for an animation in every atlas the character loads - JloorDev
				var owner = Lambda.find(others, o -> atlasHas(atlases, o, a.prefix));
				if (owner != null)
					anim.filePath = owner;
			}
			anims.push(anim);
		}

		var startAnim:String = raw.startingAnimation ?? 'idle';
		var layer:ObjectData = {
			name: 'char',
			path: stripLibrary(raw.assetPath),
			folder: '',
			keepHitboxOffset: true,
			anims: anims,
			scale: [scale, scale],
			flipX: raw.flipX == true,
			antialiasing: !isPixel,
			firstAnim: Lambda.exists(anims, a -> a.name == startAnim) ? startAnim : null
		};

		var cam:Dynamic = raw.cameraOffsets;
		return {
			meta: {flipAsPlayer: true},
			gameplay: {
				position: null,
				cameraOffset: [num(cam, 0), num(cam, 1)],
				singTime: (raw.singTime ?? 8.0) / 4,
				idleAfterSing: true,
				death: {character: id}
			},
			render: {layers: [layer]},
			icon: convertIcon(raw.healthIcon, haxe.io.Path.withoutDirectory(id))
		};
	}

	static function convertIcon(health:Dynamic, charId:String):Null<IconData> {
		var id:String = health?.id ?? charId;
		var pixel:Bool = health?.isPixel == true;
		// 0.9.0 keeps the icon inside the character folder
		var path = Lambda.find([
			VSlicePaths.rel('icon', ['id' => id]),
			VSlicePaths.rel('iconNew', ['id' => id]),
			VSlicePaths.rel('iconBase', ['id' => id])
		], p -> Paths.getPath(p, 'image') != null);
		if (path == null)
			return null;

		var sparrow = Paths.getPath('images/$path', 'xml') != null;
		var dims = sparrow ? null : pngSize(Paths.getPath(path, 'image'));
		var size = dims != null ? dims[1] : 0;
		if (!sparrow && size <= 0)
			return null;

		function anim(name:String, prefix:String, frame:Int):AnimData
			return sparrow ? {
				name: name,
				prefix: prefix,
				looped: true,
				framerate: 24
			} : {
				name: name,
				indices: [frame],
				looped: false,
				framerate: 24
				};
		// only what the mod defines in healthIcon, otherwise the engine defaults stay
		var iconScale:Null<Float> = health?.scale;
		return {
			size: pixel ? null : 150 * (iconScale ?? 1.0),
			bumpInBeats: health?.shouldBop,
			props: {
				scale: pixel && iconScale != null ? [iconScale, iconScale] : null,
				name: 'icon',
				path: path,
				folder: '',
				firstAnim: 'normal',
				flipX: health?.flipX == true,
				antialiasing: !pixel,
				frameScale: sparrow ? null : [size, size],
				anims: [anim('normal', 'idle', 0), anim('losing', 'losing', 1)]
			}
		};
	}

	static function findFile(path:String, suffixes:Array<String>):Null<String> {
		for (dir in ['images/', ''])
			for (suffix in suffixes)
				if (Library.findLib('$dir$path$suffix') != null)
					return Library.findLib('$dir$path$suffix');
		return null;
	}

	static function hasAtlas(path:String):Bool
		return findFile(path, ['.png', '/Animation.json']) != null;

	static function atlasHas(cache:Map<String, String>, path:String, prefix:String):Bool {
		if (prefix == null)
			return false;
		if (!cache.exists(path)) {
			var file = findFile(path, ['/Animation.json', '.xml']);
			cache.set(path, file != null ? sys.io.File.getContent(file) : '');
		}
		var text = cache.get(path);
		return text.indexOf('"$prefix"') >= 0 || text.indexOf('name="$prefix') >= 0;
	}
}
