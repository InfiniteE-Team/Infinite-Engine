package core.util;

import haxe.Json;
import core.assets.Library;
import core.schema.enums.AnimAssetSource;

class SpriteUtil {
	public static function resolveAnimatedSource(path:Null<String>):Null<AnimAssetSource> {
		if (path == null || StringTools.trim(path) == "")
			return null;

		final imagePath:Null<String> = Paths.image(path);

		if (imagePath == null) {
			final animJson = Library.findLib('$path/Animation.json') ?? Library.findLib('images/$path/Animation.json');
			if (animJson != null)
				return Animate(haxe.io.Path.directory(animJson));

			return null;
		}

		inline function findAtlas(ext:String):Null<String>
			return Library.findLib('$path$ext') ?? Library.findLib('images/$path$ext');

		final xmlPath = findAtlas('.xml');

		if (xmlPath != null)
			return Sparrow(imagePath, xmlPath);

		final txtPath = findAtlas('.txt');

		if (txtPath != null)
			return LibGDX(imagePath, txtPath);

		final jsonPath = findAtlas('.json');
		if (jsonPath != null && isAtlasJson(jsonPath))
			return Texture_PACKER(imagePath, jsonPath);

		return Static_IMAGE(imagePath);
	}

	/**
	 * A ".json" next to a PNG is not always an atlas (ex: "bf.json" is the character data next to "bf.png")
	 */
	public static function isAtlasJson(jsonPath:String):Bool {
		final parsed:Dynamic = try Json.parse(InfiniteUtil.readText(jsonPath)) catch (_:Dynamic) null;
		return parsed != null && (Reflect.field(parsed, 'frames') != null || Reflect.field(parsed, 'textures') != null);
	}
}
