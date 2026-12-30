package core.schema.data;

import haxe.Json;
import json2object.JsonParser;
import json2object.JsonWriter;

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
		var parsed:Null<T> = parser.fromJson(content, path);
		if (parsed != null && (parser.errors == null || parser.errors.length == 0))
			return parsed;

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
}
