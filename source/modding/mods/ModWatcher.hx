package modding.mods;

import core.assets.Library;
import core.schema.data.JsonWatcher;
import core.system.Memory;
import modding.mods.ModsRegistry;
import sys.FileSystem;

/**
 * Monitors the active mod folder and reloads when assets change. 
 * Only in developerMode.
 */
class ModWatcher {
	static inline final INTERVAL:Float = 1.0;

	static final IGNORED:Array<String> = ['hx', 'hxc'];

	static var started:Bool = false;
	static var changed:Array<String> = [];

	public static function start():Void {
		if (started || !core.ConfigMain.globalData.developerMode)
			return;
		started = true;

		Memory.hookPump();
		sys.thread.Thread.create(loop);
	}

	static function loop():Void {
		var root:String = '';
		var last:Map<String, String> = new Map();
		var pending:Array<{path:String, modified:Bool}> = [];

		while (true) {
			Sys.sleep(INTERVAL);
			try {
				var mod = ModsRegistry.currentMod;
				var current:String = ModsRegistry.onMod && mod != null && mod != '' ? '${Library.modsFolder}/$mod' : '';
				var files:Map<String, String> = new Map();
				if (current != '')
					scan(current, files);

				if (current != root) {
					root = current;
					last = files;
					pending = [];
					continue;
				}

				var quiet:Bool = true;
				for (path => stamp in files) {
					if (last.get(path) != stamp) {
						pending.push({path: path, modified: last.exists(path)});
						quiet = false;
					}
				}
				for (path in last.keys()) {
					if (!files.exists(path)) {
						pending.push({path: path, modified: false});
						quiet = false;
					}
				}
				last = files;

				if (quiet && pending.length > 0) {
					var batch = pending;
					pending = [];
					Memory.post(() -> apply(batch));
				}
			} catch (e:Dynamic) {
				trace('ModWatcher: $e');
			}
		}
	}

	static function scan(folder:String, out:Map<String, String>):Void {
		if (!FileSystem.exists(folder))
			return;

		for (name in FileSystem.readDirectory(folder)) {
			if (StringTools.startsWith(name, '.'))
				continue;

			var path = '$folder/$name';
			if (FileSystem.isDirectory(path))
				scan(path, out);
			else if (!IGNORED.contains(haxe.io.Path.extension(name).toLowerCase())) {
				var stat = FileSystem.stat(path);
				out.set(path, '${stat.mtime.getTime()}:${stat.size}');
			}
		}
	}

	static function apply(batch:Array<{path:String, modified:Bool}>):Void {
		var paths:Array<String> = [for (c in batch) if (!c.modified || !JsonWatcher.isWatching(c.path)) c.path];
		if (paths.length == 0)
			return;

		Console.log('ModWatcher: ${paths.length} file(s) changed, ${paths[0]}');

		if (changed.length == 0) {
			FlxG.signals.preStateCreate.addOnce(_ -> {
				Memory.evict(changed);
				changed = [];
			});
		}
		changed = changed.concat(paths);

		var state = Type.getClass(FlxG.state);
		if (StringTools.startsWith(Type.getClassName(state), 'modding.editors'))
			return;

		var reloader = modding.HotReloadStates.instance;
		if (reloader != null && (FlxG.state is MusicBeatState))
			reloader.reload(cast FlxG.state);
		else
			FlxG.resetState();
	}
}
