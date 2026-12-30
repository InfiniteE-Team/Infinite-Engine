package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import core.api.FileDialog;
import core.graphics.sprites.FunkinSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;

class AssetImporter {
	public static function pick(onSelect:Array<String>->Void):Void
		core.api.FileDialog.openMultiple('Select the PNG and its XML/JSON', 'Sprites|*.png;*.xml;*.json', onSelect);

	public static function copyFiles(paths:Array<String>, folder:String):{name:String, png:String, atlas:Null<String>} {
		var png:String = null;
		var atlas:String = null;

		for (file in paths) {
			switch (Path.extension(file).toLowerCase()) {
				case 'png':
					png = file;
				case 'xml' | 'json':
					atlas = file;
				default:
			}
		}

		if (png == null && atlas != null)
			png = Path.withoutExtension(atlas) + '.png';
		if (atlas == null && png != null) {
			for (ext in ['xml', 'json']) {
				final candidate = Path.withoutExtension(png) + '.$ext';
				if (Paths.exists(candidate)) {
					atlas = candidate;
					break;
				}
			}
		}
		if (png == null || !Paths.exists(png))
			throw 'Select a PNG (and its XML/JSON)';

		final name = Path.withoutExtension(Path.withoutDirectory(png));
		final atlasExt = atlas == null ? null : Path.extension(atlas).toLowerCase();

		if (atlasExt == 'json' && name == Path.withoutDirectory(folder))
			throw '$name.json would overwrite the data file, rename the atlas';

		return {
			name: name,
			png: copy(png, '$folder/$name.png'),
			atlas: atlas == null ? null : copy(atlas, '$folder/$name.$atlasExt')
		};
	}

	public static function importSprite(paths:Array<String>, folder:String):{sprite:FunkinSprite, name:String} {
		final files = copyFiles(paths, folder);
		final bmp = openfl.display.BitmapData.fromFile(files.png);
		if (bmp == null)
			throw 'Could not load ${files.name}.png';

		final graphic = FlxGraphic.fromBitmapData(bmp, true, files.png);
		final sprite = new FunkinSprite(0, 0, true);

		if (files.atlas == null) {
			sprite.loadGraphic(graphic);
		} else {
			final text = Paths.readText(files.atlas);
			sprite.frames = Path.extension(files.atlas) == 'xml' ? FlxAtlasFrames.fromSparrow(graphic,
				text) : FlxAtlasFrames.fromTexturePackerJson(graphic, text);
		}

		return {sprite: sprite, name: files.name};
	}

	static function copy(source:String, file:String):String {
		final dest = Library.writePath(file);
		final directory = Path.directory(dest);
		if (!Paths.exists(directory))
			FileSystem.createDirectory(directory);

		if (!Paths.exists(dest) || FileSystem.fullPath(source) != FileSystem.fullPath(dest))
			sys.io.File.copy(source, dest);

		Library.forget(file);
		return dest;
	}
}
