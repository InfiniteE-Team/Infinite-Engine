package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import modding.mods.ModsRegistry;
import modding.vslice.VSlice;
import core.system.Memory;

class Library {
	public static var baseFolder:String = "assets";
	public static var modsFolder:String = "mods";

	private static final IGNORED_DIRS:Array<String> = ['__MACOSX'];

	public static function initPaths():Void {
		#if android
		var externalBase = extension.androidtools.content.Context.getExternalFilesDir();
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

			if (VSlice.isActive()) {
				candidates.push(Path.join([modRoot, 'shared', file]));
				if (file.startsWith('game/')) {
					var rest = file.substr(5);
					candidates.push(Path.join([modRoot, 'data', rest]));
					candidates.push(Path.join([baseFolder, 'vslice', rest]));
				}
			}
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

	private static inline function cacheModPath(key:String, value:Null<String>):Void
		@:privateAccess Memory.pathCache.set(key, value);

	private static function ensureDirectory(path:String):Void {
		if (Paths.exists(path))
			return;
		try {
			FileSystem.createDirectory(path);
		} catch (e:Dynamic) {
			Console.log('Could not create $path: $e', true);
		}
	}
}
