package core.schema.data;

import core.schema.data.song.SongData;
import haxe.Json;
import json2object.JsonParser;
import json2object.JsonWriter;
import json2object.Error;
import json2object.ErrorUtils;

class FormatJson2Obj {
	public static function readJson<T>(path:String, createParser:Void->Dynamic, ?callback:Void->Void):Null<T> {
		if (path == null || !Paths.exists(path))
			return null;

		var content:Null<String> = Paths.readText(path);
		if (content == null)
			return null;

		#if HSCRIPT_ALLOWED
		if (core.ConfigMain.globalData.developerMode && callback != null)
			JsonWatcher.watch(path, callback);
		#end

		var parser:Dynamic = createParser();
		try {
			var parsed:Null<T> = parser.fromJson(content, path);
			var errors:Array<Error> = parser.errors;
			if (parsed != null && errors.length == 0)
				return parsed;

			trace('json2object failed in $path:\n' + ErrorUtils.convertErrorArray(errors));
		} catch (e:Dynamic) {
			trace('json2object could not read $path: $e');
		}

		return FormatJson.readJson(path, callback);
	}

	public static function stringifyTyped<T>(value:T, createWriter:Void->Dynamic, pretty:Bool = true):String {
		if (value != null) {
			var writer:Dynamic = createWriter();
			var output:String = writer.write(value, pretty ? '  ' : null);
			if (output != null)
				return output;
		}

		return Json.stringify(value, null, pretty ? '  ' : null);
	}

	public static function readSong(path:String, ?callback:Void->Void):Null<SongData>
		return readJson(path, () -> new JsonParser<SongData>(), callback);

	public static function stringifySong(data:SongData, pretty:Bool = true):String
		return stringifyTyped(data, () -> new JsonWriter<SongData>(), pretty);

	public static function parseDynamic(json:hxjsonast.Json, name:String):Dynamic
		return hxjsonast.Tools.getValue(json);

	public static function writeDynamic(value:Dynamic):String
		return Json.stringify(value);
}
