package modding.scripting;

import haxe.io.Path;
import hxscript.Script;
import hxscript.error.Sink;
import modding.scripting.interp.GameInterp;

typedef ScriptEntry = {
	final script:Script;
	final path:String;
	var lastModified:Float;
}

typedef CachedCall = {
	final script:Script;
	final fun:Dynamic;
}

class ScriptHandler {
	static final ALIASES:Map<String, Array<String>> = [
		"onCreate" => ["onCreate", "create", "onLoad"],
		"postCreate" => ["postCreate", "onPostCreate", "loaded"],
		"onUpdate" => ["onUpdate", "update"],
		"postUpdate" => ["postUpdate", "onPostUpdate"],
		"onDestroy" => ["onDestroy", "destroy", "onUnload"],
		"onPause" => ["onPause", "pause"],
		"onResume" => ["onResume", "resume"],
		"onCountdown" => ["onCountdown", "countdown"],
		"onEndSong" => ["onEndSong", "endSong", "finish"],
		"onBeatHit" => ["onBeatHit", "beatHit"],
		"onStepHit" => ["onStepHit", "stepHit"],
	];

	public var hasScripts(get, never):Bool;

	inline function get_hasScripts():Bool
		return entries.length > 0;

	final entries:Array<ScriptEntry> = [];
	final pendingPaths:Array<String> = [];
	final extraVars:Map<String, Dynamic> = [];
	final callCache:Map<String, Array<CachedCall>> = new Map();

	var superInstance:Dynamic;

	public function new(superInstance:Dynamic)
		this.superInstance = superInstance;

	public function expose(name:String, value:Dynamic):Void {
		extraVars.set(name, value);
		for (entry in entries)
			entry.script.variables.set(name, value);
	}

	public function loadFolder(folder:String):Void {
		final dir = core.assets.Library.findLib(folder);
		if (dir == null)
			return;

		final files:Map<String, String> = new Map();
		for (path in ScriptModule.getOrScanFolder(dir))
			files.set(Path.withoutDirectory(path), path);

		for (_ => path in files)
			load(path);
	}

	public function load(path:String):Void {
		if (path == null)
			return;

		pendingPaths.push(path);
		Console.log('[ScriptHandler] find: $path');
	}

	public function executeAll():Void {
		for (path in pendingPaths) {
			final script = buildScript(path);
			if (script == null)
				continue;

			entries.push({
				script: script,
				path: path,
				lastModified: sys.FileSystem.stat(path).mtime.getTime()
			});
		}
		pendingPaths.resize(0);
		callCache.clear();

		ScriptModule.compileModulesIfAvailable();
	}

	public function call(hook:ScriptHooks, args:Array<Dynamic>):Dynamic {
		if (!hasScripts)
			return null;

		var result:Dynamic = null;
		for (fn in resolveHookFns(hook))
			result = safeCall(fn.script, fn.fun, args);

		return result;
	}

	public function callCancellable(hook:ScriptHooks, args:Array<Dynamic>):Bool {
		if (!hasScripts)
			return false;

		for (fn in resolveHookFns(hook))
			if (safeCall(fn.script, fn.fun, args) == true)
				return true;

		return false;
	}

	function resolveHookFns(hook:ScriptHooks):Array<CachedCall> {
		final cached = callCache.get(hook);
		if (cached != null)
			return cached;

		final fns:Array<CachedCall> = [];
		for (entry in entries) {
			for (alias in hook.getAliases()) {
				final fun = entry.script.variables.get(alias);
				if (fun != null && Reflect.isFunction(fun)) {
					fns.push({script: entry.script, fun: fun});
					break;
				}
			}
		}

		callCache.set(hook, fns);
		return fns;
	}

	public function hotReload():Void {
		for (entry in entries) {
			if (!Paths.exists(entry.path))
				continue;

			final mtime = sys.FileSystem.stat(entry.path).mtime.getTime();
			if (mtime > entry.lastModified)
				reload(entry, mtime);
		}
	}

	public function destroy():Void {
		for (entry in entries) {
			@:privateAccess entry.script.interp.variables = new hxscript.runtime.Bindings();
			final interp = Std.downcast(entry.script.interp, GameInterp);
			if (interp != null)
				interp.setContext(null);
		}

		entries.resize(0);
		pendingPaths.resize(0);
		callCache.clear();
		extraVars.clear();
		superInstance = null;
	}

	function buildScript(path:String):Null<Script> {
		final rawContent = try {
			sys.io.File.getContent(path);
		} catch (e) {
			Console.log('[${Path.withoutDirectory(path)}] Cannot read file: ${e.message}');
			return null;
		}

		final content = ScriptModule.scanAndLoadImports(rawContent, path);
		final scriptName = Path.withoutDirectory(path);
		final script = new Script(content, scriptName, ScriptModule.globalEnv);

		script.onParsingError = error -> Console.log('[$scriptName] Parse error: ${error.message}');
		script.onProgramError = error -> {
			final d = Sink.history[Sink.history.length - 1];
			final line = d != null ? '${d.line}' : '?';
			Console.log('[$scriptName:$line] Script error: ${error.message}');
		};

		setupScript(script);
		script.start();
		return script;
	}

	function setupScript(script:Script):Void {
		final interp = Std.downcast(script.interp, GameInterp);
		if (interp != null)
			interp.setContext(superInstance);

		script.variables.set('this', superInstance);
		for (name => value in extraVars)
			script.variables.set(name, value);
	}

	function reload(entry:ScriptEntry, newMtime:Float):Void {
		#if hxscript_cppia
		hxscript.compile.Compiler.reset();
		#end
		if (ScriptModule.moduleRegistry.exists(entry.path))
			ScriptModule.moduleRegistry.get(entry.path).snapshot();

		invalidateCacheForScript(entry.script);

		final content = ScriptModule.scanAndLoadImports(sys.io.File.getContent(entry.path), entry.path);
		entry.script.parse(content);
		setupScript(entry.script);
		entry.script.start();

		entry.lastModified = newMtime;
		Console.log('[ScriptHandler] hot-reloaded: ${entry.path}');
	}

	function invalidateCacheForScript(script:Script):Void {
		for (key in callCache.keys()) {
			final fns = callCache.get(key);

			final filtered = fns.filter(fn -> fn.script != script);
			if (filtered.length != fns.length)
				callCache.set(key, filtered);
		}
	}

	function safeCall(script:Script, fun:Dynamic, args:Array<Dynamic>):Dynamic {
		try {
			return Reflect.callMethod(script.interp, fun, args);
		} catch (e:haxe.Exception) {
			var line = '?';
			if (Std.isOfType(e, hxscript.error.InterpException)) {
				final d = (cast e : hxscript.error.InterpException).toDiagnostic();
				if (d.line > 0)
					line = '${d.line}';
			}

			Console.log('[${script.name}:$line] Runtime error: ${e.message}');
			return null;
		}
	}

	public function iterator():Iterator<Script> {
		var i = 0;
		return {
			hasNext: () -> i < entries.length,
			next: () -> entries[i++].script
		};
	}
}
