package modding.vslice;

import sys.FileSystem;
import core.schema.data.menus.FreeplayData;
import core.schema.data.menus.storymenu.WeekData;
import core.schema.data.extensions.SpriteData.ObjectData;
import modding.vslice.VSlice.*;

class VSliceSongs {
	public static function metadata(song:String):Dynamic
	return readMod(VSlicePaths.rel('metadata', ['id' => song])) ?? readMod(VSlicePaths.rel('metadataNew', ['id' => song]));

	public static function chart(song:String):Dynamic
		return readMod(VSlicePaths.rel('chart', ['id' => song])) ?? readMod(VSlicePaths.rel('chartNew', ['id' => song]));

	public static function difficulties(song:String):Array<String> {
		var list:Array<Dynamic> = metadata(song)?.playData?.difficulties;
		return list != null ? [for (d in list) Std.string(d)] : [];
	}

	public static function albumArt(id:String):Null<String> {
		if (id == null)
			return null;
		var art:String = readMod(VSlicePaths.rel('albumNew', ['id' => id]))?.albumArtAsset ?? readMod(VSlicePaths.rel('album', ['id' => id]))?.albumArtAsset;
		if (art == null)
			return null;
		art = stripLibrary(art);
		return Paths.getPath(art, 'image') != null ? art : null;
	}

	static function songEntry(id:String):Null<SongData> {
		var meta:Dynamic = metadata(id);
		if (meta == null)
			return null;

		var timeChanges:Array<Dynamic> = meta.timeChanges;
		return {
			song: id,
			icon: meta.playData?.characters?.opponent,
			bpm: timeChanges != null && timeChanges.length > 0 ? timeChanges[0].bpm : null,
			artist: meta.artist,
			album: albumArt(meta.playData?.album)
		};
	}

	public static function weeks():Array<WeekData> {
		var weeks:Array<WeekData> = [];
		for (file in sortedJson(VSlicePaths.rel('levelsDirNew')) ?? sortedJson(VSlicePaths.rel('levelsDir'))) {
			var level:Dynamic = readMod(VSlicePaths.rel('levelNew', ['file' => file])) ?? readMod(VSlicePaths.rel('level', ['file' => file]));
			if (level == null || level.visible == false || level.songs == null)
				continue;

			var songs = [for (id in (level.songs : Array<Dynamic>)) songEntry(Std.string(id))].filter(s -> s != null);
			if (songs.length == 0)
				continue;

			var week = file.substr(0, file.length - 5);
			weeks.push({
				week: week,
				priority: weeks.length,
				weekGraphic: level.titleAsset != null ? stripLibrary(level.titleAsset) : null,
				chars: [],
				charProps: [for (i => p in (level.props ?? []:Array<Dynamic>)) storyProp(p, i)].filter(p -> p != null),
				color: level.background,
				description: level.name ?? week,
				songs: songs
			});
		}
		return weeks;
	}

	static function storyProp(prop:Dynamic, index:Int):Null<ObjectData> {
		var path = stripLibrary(prop.assetPath);
		// the V-Slice menu band starts at y 56 and ours at 70 - JloorDev
		var position = [num(prop.offsets, 0) + FlxG.width * 0.25 * index, num(prop.offsets, 1) + 14];
		if (core.assets.Library.findLib('images/$path.png') == null) {
			var engineProp:ObjectData = FormatJson.readJson(Paths.getPath('menus/storymenu/chars/${haxe.io.Path.withoutDirectory(path)}', 'json'));
			if (engineProp != null)
				engineProp.position = position;
			return engineProp;
		}
		var scale:Float = prop.scale ?? 1.0;
		return {
			name: haxe.io.Path.withoutDirectory(path),
			path: path,
			position: position,
			folder: '',
			scale: [scale, scale],
			anims: [
				for (a in (prop.animations ?? [] : Array<Dynamic>))
					{
						name: a.name,
						prefix: a.prefix,
						indices: a.frameIndices,
						framerate: a.frameRate ?? 24,
						looped: a.looped == true
					}
			]
		};
	}

	public static function freeplay():FreeplayData {
		var ids:Array<String> = [];
		for (week in weeks())
			for (s in week.songs)
				if (!ids.contains(s.song))
					ids.push(s.song);

		var dir = '${modRoot()}/data/songs';
		if (Paths.exists(dir)) {
			var rest = [
				for (f in FileSystem.readDirectory(dir)) if (!ids.contains(f) && FileSystem.isDirectory('$dir/$f')) f
			];
			rest.sort(Reflect.compare);
			ids = ids.concat(rest);
		}

		return {songData: [for (id in ids) songEntry(id)].filter(s -> s != null)};
	}
}
