package core.util;

import core.assets.Library;
import core.schema.enums.AnimAssetSource;

class SpriteUtil {
	public static function resolveAnimatedSource(path:Null<String>):Null<AnimAssetSource> {
		if (path == null || StringTools.trim(path) == "")
			return null;

		final imagePath:Null<String> = Paths.getPath(path, IMAGE);

		if (imagePath == null) {
			final folder = Library.findLib(path) ?? Library.findLib('images/$path');
			if (folder != null && Paths.exists('$folder/Animation.json'))
				return Animate(folder);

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
		if (jsonPath != null) {
			final content = InfiniteUtil.readText(jsonPath);
			final parsed:Dynamic = try haxe.Json.parse(content) catch (_:Dynamic) null;
			if (parsed != null && (Reflect.field(parsed, 'frames') != null || Reflect.field(parsed, 'textures') != null))
				return Texture_PACKER(imagePath, jsonPath);
		}

		return Static_IMAGE(imagePath);
	}
}
