package modding.scripting.types;

import hxscript.Module;
import hxscript.Environment;
import modding.scripting.ScriptHandler;
import modding.scripting.ScriptModule;

class ScriptClass {
	static final CLASS_REGEX = ~/\b(public|private|final|extern)?\s*class\s+[a-zA-Z_]\w*\b/;
	static final EXTENDS_REGEX = ~/\b(extends|implements)\b/;
	static final COMMENT_REGEX = ~/(\/\/[^\n]*|\/\*[\s\S]*?\*\/)/g;

	public static function switchState(className:String, ?args:Array<Dynamic>):Void {
		var state = load(className, args);
		if (state == null) {
			FlxG.switchState(() ->
				new states.CrashState('ScriptClass: State "$className" not found.\n\nMake sure the file exists at:\n  source/states/$className.hx\n\nInside your mod or the base engine folder.'));
			return;
		}
		MusicBeatState.switchState(() -> state);
	}

	public static function load(className:String, ?args:Array<Dynamic>):MusicBeatState {
		var path = Paths.stateScript(className);

		if (path == null || !Paths.exists(path)) {
			Console.log('ScriptClass: Not found source/states/$className.hx', true);
			return loadStateFallback(className, args);
		}

		var content = sys.io.File.getContent(path);

		if (#if LUA_ALLOWED !isLua(path) && #end checkIsClass(content)) {
			var state = loadAsClass(path, className, content, args);
			if (state != null) {
				state.scriptClassName = className;
				return state;
			}
			return loadStateFallback(className, args);
		}

		var state = new MusicBeatState();
		var handler = new ScriptHandler(state);
		handler.load(path);
		handler.executeAll();
		@:privateAccess state.script = handler;
		return state;
	}

	static function loadStateFallback(className:String, ?args:Array<Dynamic>):MusicBeatState {
		var basePath = '${core.assets.Library.baseFolder}/source/states/$className.hx';
		if (Paths.exists(basePath)) {
			Console.log('ScriptClass: Fallback > base engine $className', true);
			var content = sys.io.File.getContent(basePath);
			if (checkIsClass(content)) {
				var state:MusicBeatState = loadAsClass(basePath, className, content, args);
				if (state != null)
					return state;
			}
		}

		var nativeCls = Type.resolveClass('states.$className');
		if (nativeCls != null) {
			Console.log('ScriptClass: Fallback > native class states.$className', true);
			return cast Type.createInstance(nativeCls, args ?? []);
		}

		Console.log('ScriptClass: No fallback found for $className', true);
		return null;
	}

	public static function loadSub(className:String, ?args:Array<Dynamic>):states.substates.MusicBeatSubstate {
		var path = Paths.substateScript(className);

		if (path == null || !Paths.exists(path)) {
			Console.log('ScriptClass: Not found source/substates/$className.hx', true);
			return loadSubFallback(className, args);
		}

		var content = sys.io.File.getContent(path);

		if (#if LUA_ALLOWED !isLua(path) && #end checkIsClass(content)) {
			var sub = loadAsClass(path, className, content, args);
			return sub != null ? sub : loadSubFallback(className, args);
		}

		var substate = new states.substates.MusicBeatSubstate();
		var handler = new ScriptHandler(substate);
		handler.load(path);
		handler.executeAll();
		@:privateAccess substate.script = handler;
		return substate;
	}

	static function loadSubFallback(className:String, ?args:Array<Dynamic>):states.substates.MusicBeatSubstate {
		var basePath = '${core.assets.Library.baseFolder}/source/substates/$className.hx';
		if (Paths.exists(basePath)) {
			Console.log('ScriptClass: Fallback > base engine substate $className', true);
			var content = sys.io.File.getContent(basePath);
			if (checkIsClass(content)) {
				var sub:states.substates.MusicBeatSubstate = loadAsClass(basePath, className, content, args);
				if (sub != null)
					return sub;
			}
		}

		var nativeCls = Type.resolveClass('states.substates.$className');
		if (nativeCls != null) {
			Console.log('ScriptClass: Fallback > native substate states.substates.$className', true);
			return cast Type.createInstance(nativeCls, args ?? []);
		}

		Console.log('ScriptClass: No fallback found for substate $className', true);
		return null;
	}

	public static function openSubstate(className:String, ?args:Array<Dynamic>):Void {
		var sub = loadSub(className, args);
		if (sub == null) {
			Console.log('ScriptClass: Cannot open substate "$className" — not found.', true);
			return;
		}
		FlxG.state.openSubState(sub);
	}

	public static function loadAsClass<T>(path:String, className:String, content:String, args:Array<Dynamic>):T {
		var allModules:Array<Module> = [];
		for (_ => mod in ScriptModule.moduleRegistry)
			allModules.push(mod);

		var env = new hxscript.Environment(allModules);

		for (k => v in ScriptModule.globalEnv.variables)
			env.variables.set(k, v);

		var module:Module;
		try {
			module = new Module(content, className, [], path);
		} catch (e) {
			Console.log('ScriptClass: parse error $className > ${e.message}', true);
			return null;
		}

		env.addModule(module);

		try {
			env.start();
		} catch (e) {
			Console.log('ScriptClass: runtime error starting $className > ${e.message}', true);
			return null;
		}

		var type = env.resolve(className);
		if (type == null) {
			Console.log('ScriptClass: Class "$className" not found in $path', true);
			return null;
		}

		if (!(type is hxscript.types.ScriptedClass)) {
			Console.log('ScriptClass: "$className" is not a class', true);
			return null;
		}

		var cls:hxscript.types.ScriptedClass = cast type;
		return cast cls.typeCreateInstance(args ?? []);
	}

	#if LUA_ALLOWED
	static inline function isLua(path:String):Bool
		return StringTools.endsWith(path, '.lua');
	#end

	static function checkIsClass(content:String):Bool {
		var clean = COMMENT_REGEX.replace(content, '');
		return CLASS_REGEX.match(clean) || EXTENDS_REGEX.match(clean);
	}
}
