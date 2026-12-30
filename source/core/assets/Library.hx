package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import modding.mods.ModsRegistry;
import core.system.Memory;
#if V_SLICE_SUPPORT
import modding.vslice.VSliceUtil;
#end
#if android
import extension.androidtools.content.Context;
#end

class Library {
	public static var baseFolder:String = "assets";
	public static var modsFolder:String = "mods";

	private static final IGNORED_DIRS:Array<String> = ['__MACOSX'];

	public static function initPaths():Void {
		#if android
		var externalBase = Context.getExternalFilesDir();
		if (externalBase == null || externalBase == '') {
			externalBase = '/sdcard/Android/data/com.infiniteTeam.infiniteEngine/files';
		}

		modsFolder = Path.join([externalBase, 'mods']);
		baseFolder = Path.join([externalBase, 'assets']);

		ensureDirectory(modsFolder);
		ensureDirectory(baseFolder);

		Console.log('Android paths - base: $baseFolder / mods: $modsFolder');
		#end
	}

	public static function getAvailableMods():Array<String> {
		ensureDirectory(modsFolder);

		if (!Paths.exists(modsFolder) || !FileSystem.isDirectory(modsFolder)) {
			return [];
		}

		var modNames:Array<String> = [];
		for (item in FileSystem.readDirectory(modsFolder)) {
			if (item.startsWith('.') || IGNORED_DIRS.contains(item))
				continue;

			var fullPath = Path.join([modsFolder, item]);
			if (FileSystem.isDirectory(fullPath)) {
				modNames.push(item);
			}
		}

		return modNames;
	}

	public static function reloadMods():Void {
		Memory.clearModCache();
		ModsRegistry.mods = getAvailableMods();

		trace('Mods scan -> cwd: ${Sys.getCwd()} | found: ${ModsRegistry.mods}');

		var savedMod:String = SaveData.data.currentMod;
		if (savedMod != null && savedMod != '' && ModsRegistry.mods.contains(savedMod)) {
			ModsRegistry.currentMod = savedMod;
			ModsRegistry.onMod = SaveData.data.onMod ?? true;
		} else {
			ModsRegistry.onMod = false;
			ModsRegistry.currentMod = '';
		}
	}

	public static function findLib(file:String):Null<String> {
		@:privateAccess {
			if (Memory.pathCache.exists(file))
				return Memory.pathCache.get(file);
			if (Memory.persistentPathCache.exists(file))
				return Memory.persistentPathCache.get(file);
		}
		if (hasActiveMod()) {
			var modRoot = Path.join([modsFolder, ModsRegistry.currentMod]);
			var candidates:Array<String> = [Path.join([modRoot, file])];

			#if V_SLICE_SUPPORT
			if (VSliceUtil.active() != null)
				for (extra in VSliceUtil.active().pathCandidates(file, modRoot, baseFolder))
					candidates.push(extra);
			#end
			for (candidate in candidates) {
				if (Paths.exists(candidate)) {
					cacheModPath(file, candidate);
					return candidate;
				}
			}
		}
		var basePath = Path.join([baseFolder, file]);
		if (Paths.exists(basePath)) {
			@:privateAccess Memory.persistentPathCache.set(file, basePath);
			return basePath;
		}
		cacheModPath(file, null);
		return null;
	}

	private static inline function hasActiveMod():Bool
		return ModsRegistry.onMod && ModsRegistry.currentMod != null && ModsRegistry.currentMod != '';

	private static inline function cacheModPath(key:String, value:Null<String>):Void {
		@:privateAccess Memory.pathCache.set(key, value);
	}

	private static function ensureDirectory(path:String):Void {
		if (Paths.exists(path))
			return;
		try {
			FileSystem.createDirectory(path);
		} catch (e:Dynamic) {
			Console.log('Could not create $path: $e', true);
		}
	}

	// base folder first, then the active mod (priority)
	public static function getRoots():Array<String> {
		var roots = [baseFolder];
		if (hasActiveMod())
			roots.push(Path.join([modsFolder, ModsRegistry.currentMod]));
		return roots;
	}

	public static function forget(file:String):Void {
		@:privateAccess {
			Memory.pathCache.remove(file);
			Memory.persistentPathCache.remove(file);
		}
	}

	public static function writePath(file:String):String {
		var roots = getRoots();
		return Path.join([roots[roots.length - 1], file]);
	}

	// names of every name.json in a folder, base and mod together
	public static function listJsonAssets(folder:String):Array<String> {
		var names:Array<String> = [];
		for (root in getRoots()) {
			var path = Path.join([root, folder]);
			if (!Paths.exists(path) || !FileSystem.isDirectory(path))
				continue;

			for (entry in FileSystem.readDirectory(path)) {
				var name:String = null;
				if (FileSystem.isDirectory('$path/$entry')) {
					if (Paths.exists('$path/$entry/$entry.json'))
						name = entry;
				} else if (StringTools.endsWith(entry, '.json'))
					name = Path.withoutExtension(entry);

				if (name != null && !names.contains(name))
					names.push(name);
			}
		}
		names.sort(Reflect.compare);
		return names;
	}
}
