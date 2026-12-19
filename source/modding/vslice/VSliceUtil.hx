package modding.vslice;

import modding.vslice.format.InterfaceFormat;
import core.schema.data.game.objects.CharacterData;

class VSliceUtil {
	static var list:Array<InterfaceFormat> = [];

	public static function register(format:InterfaceFormat):Void {
		if (format != null && !list.contains(format))
			list.push(format);
	}

	public static function active():Null<InterfaceFormat> {
		for (f in list)
			if (f.isActive())
				return f;
		return null;
	}

	public static function ownsPath(path:String, baseRoot:String):Bool {
		for (f in list)
			if (f.ownsPath(path, baseRoot))
				return true;
		return false;
	}

	public static function baseMetadata(song:String, diff:String):Dynamic {
		for (f in list) {
			var meta = f.baseMetadata(song, diff);
			if (meta != null)
				return meta;
		}
		return null;
	}

	public static function applyMeta(raw:Dynamic, meta:Dynamic):Void
		for (f in list)
			f.applyMeta(raw, meta);

	public static function readCharacter(path:String):Null<CharacterData> {
		for (f in list) {
			var c = f.character(path);
			if (c != null)
				return c;
		}
		return FormatJson.readJson(path);
	}
}
