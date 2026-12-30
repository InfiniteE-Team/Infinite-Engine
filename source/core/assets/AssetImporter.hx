package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import core.api.FileDialog;
import core.graphics.sprites.FunkinSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;

class AssetImporter {
	public static function pick(onSelect:Array<String>->Void):Void
		FileDialog.openMultiple('PNG + XML/JSON, or Animation.json (Animate)', 'Sprites|*.png;*.xml;*.json', onSelect);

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
		final source = animateFolder(paths);
		if (source != null)
			return importAnimate(source, folder);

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

	static function animateFolder(paths:Array<String>):Null<String> {
		for (file in paths) {
			final fileName = Path.withoutDirectory(file);
			if (fileName != 'Animation.json' && !StringTools.startsWith(fileName, 'spritemap'))
				continue;

			final dir = Path.directory(Path.normalize(file));
			if (Paths.exists('$dir/Animation.json'))
				return dir;
		}
		return null;
	}

	static function importAnimate(source:String, folder:String):{sprite:FunkinSprite, name:String} {
		final name = Path.withoutDirectory(source);
		copyFolder(source, '$folder/$name');

		final frames = animate.FlxAnimateFrames.fromAnimate(Library.writePath('$folder/$name'));
		if (frames == null)
			throw 'Could not load the Animate atlas "$name"';

		final sprite = new FunkinSprite(0, 0, true);
		sprite.frames = frames;
		return {sprite: sprite, name: name};
	}

	static function copyFolder(source:String, folder:String):Void {
		for (entry in FileSystem.readDirectory(source)) {
			final path = '$source/$entry';
			if (FileSystem.isDirectory(path))
				copyFolder(path, '$folder/$entry');
			else
				copy(path, '$folder/$entry');
		}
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
