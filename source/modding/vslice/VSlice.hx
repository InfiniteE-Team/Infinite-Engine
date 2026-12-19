package modding.vslice;

import sys.FileSystem;
import core.assets.Library;
import modding.mods.ModsRegistry;

class VSlice {
	static var checkedMod:String = null;
	static var active:Bool = false;

	public static function isActive():Bool {
		if (!ModsRegistry.onMod || (ModsRegistry.currentMod ?? '') == '')
			return false;
		if (checkedMod != ModsRegistry.currentMod) {
			checkedMod = ModsRegistry.currentMod;
			active = Paths.exists('${modRoot()}/${VSlicePaths.rel('meta')}');
		}
		return active;
	}

	public static function modRoot():String
		return '${Library.modsFolder}/${ModsRegistry.currentMod}';

	public static function readMod(rel:String):Dynamic {
		var path = '${modRoot()}/$rel';
		return Paths.exists(path) ? FormatJson.readJson(path) : null;
	}

	// applies the JSON Patch ops a mod puts in _merge over a base game file - JloorDev
	public static function applyMerge(rel:String, data:Dynamic):Dynamic {
		var ops:Array<Dynamic> = isActive() ? readMod(VSlicePaths.rel('merge', ['rel' => rel])) : null;
		if (ops == null || data == null)
			return data;
		for (op in ops) {
			var parts = Std.string(op.path).split('/').slice(1);
			if (parts.length == 0)
				continue;
			var parent:Dynamic = data;
			for (i in 0...parts.length - 1)
				parent = Std.isOfType(parent, Array) ? parent[Std.parseInt(parts[i])] : Reflect.field(parent, parts[i]);
			if (parent == null)
				continue;
			var key = parts[parts.length - 1];
			if (!Std.isOfType(parent, Array)) {
				if (op.op == 'remove')
					Reflect.deleteField(parent, key);
				else if (op.op == 'add' || op.op == 'replace')
					Reflect.setField(parent, key, op.value);
				continue;
			}
			var list:Array<Dynamic> = parent;
			var at = key == '-' ? list.length : Std.parseInt(key);
			switch (op.op) {
				case 'add':
					list.insert(at, op.value);
				case 'replace':
					list[at] = op.value;
				case 'remove':
					list.splice(at, 1);
			}
		}
		return data;
	}

	public static function sortedJson(rel:String):Array<String> {
		var dir = '${modRoot()}/$rel';
		if (!Paths.exists(dir) || !FileSystem.isDirectory(dir))
			return [];
		var files = [for (f in FileSystem.readDirectory(dir)) if (StringTools.endsWith(f, '.json')) f];
		files.sort(Reflect.compare);
		return files;
	}

	public static function stripLibrary(path:String):String {
		var colon = path.indexOf(':');
		return colon >= 0 ? path.substr(colon + 1) : path;
	}

	public static function num(arr:Dynamic, i:Int):Float {
		var v:Dynamic = arr != null ? arr[i] : null;
		return v != null ? v : 0.0;
	}

	public static function pngSize(path:String):Null<Array<Int>> {
		if (path == null)
			return null;
		try {
			var input = sys.io.File.read(path);
			var head = input.read(24);
			input.close();
			var int = (at:Int) -> (head.get(at) << 24) | (head.get(at + 1) << 16) | (head.get(at + 2) << 8) | head.get(at + 3);
			return [int(16), int(20)];
		} catch (e:Dynamic) {
			return null;
		}
	}

	public static function pair(v:Dynamic, fallback:Float):Array<Float> {
		if (v == null)
			return [fallback, fallback];
		if (Std.isOfType(v, Array))
			return [num(v, 0), num(v, 1)];
		var f:Float = v;
		return [f, f];
	}
}
