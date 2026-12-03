package core.assets;

import sys.FileSystem;
import modding.mods.ModsRegistry;

class Library {
	public static var baseFolder:String = "assets";
	public static var modsFolder:String = "mods";

	public function new() {}

	public static function initPaths():Void {
		#if android
		var externalBase = extension.androidtools.content.Context.getExternalFilesDir();
		if (externalBase == null || externalBase == '')
			externalBase = '/sdcard/Android/data/com.infiniteTeam.infiniteEngine/files';
		modsFolder = haxe.io.Path.join([externalBase, 'mods']);
		baseFolder = haxe.io.Path.join([externalBase, 'assets']);

		for (folder in [modsFolder, baseFolder]) {
			if (!sys.FileSystem.exists(folder)) {
				try {
					sys.FileSystem.createDirectory(folder);
				} catch (e:Dynamic) {
					Console.log('could not create $folder: $e', true);
				}
			}
		}

		Console.log('Android paths — base: $baseFolder | mods: $modsFolder');
		#end
	}

	public static function getAvailableMods():Array<String> {
		var modNames:Array<String> = [];

		if (!FileSystem.exists(modsFolder)) {
			try {
				FileSystem.createDirectory(modsFolder);
			} catch (e:Dynamic) {}
		}

		if (FileSystem.exists(modsFolder) && FileSystem.isDirectory(modsFolder)) {
			for (item in FileSystem.readDirectory(modsFolder)) {
				if (item.startsWith('.') || item == '__MACOSX')
					continue;

				var fullPath = '$modsFolder/$item';
				if (FileSystem.isDirectory(fullPath)) {
					modNames.push(item);
				}
			}
		}

		return modNames;
	}

	public static function reloadMods():Void {
		clearModCache();
		ModsRegistry.mods = getAvailableMods();

		trace('Mods scan -> cwd: ${Sys.getCwd()} | found: ${ModsRegistry.mods}');

		var savedMod = SaveData.data.currentMod;
		var savedOnMod = SaveData.data.onMod;

		if (savedMod != null && savedMod != '' && ModsRegistry.mods.contains(savedMod)) {
			ModsRegistry.currentMod = savedMod;
			ModsRegistry.onMod = savedOnMod != null ? savedOnMod : true;
		} else {
			ModsRegistry.onMod = false;
			ModsRegistry.currentMod = '';
		}
	}

	public static function findLib(file:String):String {
		if (ModsRegistry.onMod && ModsRegistry.currentMod != null && ModsRegistry.currentMod != '') {
			var currentModPath = '$modsFolder/${ModsRegistry.currentMod}/$file';
			if (FileSystem.exists(currentModPath)) {
				@:privateAccess Paths.pathCache.set(file, currentModPath);
				return currentModPath;
			}
		}

		@:privateAccess {
			if (Paths.persistentPathCache.exists(file))
				return Paths.persistentPathCache.get(file);
			if (Paths.pathCache.exists(file))
				return Paths.pathCache.get(file);
		}

		if (ModsRegistry.onMod) {
			if (ModsRegistry.currentMod != null && ModsRegistry.currentMod != '') {
				var sharedPath = '$modsFolder/${ModsRegistry.currentMod}/shared/$file';
				if (modding.vslice.VSlice.isActive() && FileSystem.exists(sharedPath)) {
					@:privateAccess
					Paths.pathCache.set(file, sharedPath);
					return sharedPath;
				}
				// V-Slice mods keep data/characters, data/stages... without the game folder -JloorDev
				if (modding.vslice.VSlice.isActive() && file.startsWith('game/')) {
					var rest = file.substr('game/'.length);
					// base game files the mod expects, its _merge patches are written against these -JloorDev
					for (vslicePath in ['$modsFolder/${ModsRegistry.currentMod}/data/$rest', '$baseFolder/vslice/$rest'])
						if (FileSystem.exists(vslicePath)) {
							@:privateAccess
							Paths.pathCache.set(file, vslicePath);
							return vslicePath;
						}
				}
			}
		}

		var basePath = '$baseFolder/$file';
		if (FileSystem.exists(basePath)) {
			@:privateAccess
			Paths.persistentPathCache.set(file, basePath);
			return basePath;
		}
		return null;
	}

	public static function clearModCache():Void {
		@:privateAccess {
			var pathsToRemove = [
				for (k => v in Paths.pathCache)
					if (v != null && (v.startsWith(modsFolder) || v.startsWith('$baseFolder/vslice/'))) k
			];
			for (trash in pathsToRemove)
				Paths.pathCache.remove(trash);

			var assetsToRemove = [
				for (k in Paths.cache.keys())
					if (k.startsWith(modsFolder)) k
			];
			for (trashes in assetsToRemove) {
				var asset = Paths.cache.get(trashes);
				if (asset is flixel.graphics.frames.FlxFramesCollection) {
					var fc = cast(asset, flixel.graphics.frames.FlxFramesCollection);
					fc.parent?.bitmap?.dispose();
					if (fc.parent != null)
						FlxG.bitmap.remove(fc.parent);
					fc.destroy();
				} else if (asset is flixel.graphics.FlxGraphic) {
					var graphic = cast(asset, flixel.graphics.FlxGraphic);
					graphic.bitmap?.dispose();
					FlxG.bitmap.remove(graphic);
					graphic.destroy();
				}
				Paths.cache.remove(trashes);
			}
			Paths.persistentPathCache.clear();
		}

		states.menus.StoryMenuState.weeksCache = null;
		states.menus.FreeplayState.curSelected = 0;
		states.menus.FreeplayState.curDiff = 0;

		core.audio.Sound.clearGlobalCache();
	}
}
