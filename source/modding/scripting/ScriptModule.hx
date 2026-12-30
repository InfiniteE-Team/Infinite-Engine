package modding.scripting;

import haxe.io.Path;
import hxscript.Module;
import sys.io.File;
import core.assets.Library;
#if hxscript_cppia
import hxscript.compile.Compiler;
#end
import modding.mods.ModsRegistry;
import modding.scripting.interp.ScriptEnvironment;

class ScriptModule {
	public static final globalEnv:ScriptEnvironment = new ScriptEnvironment();
	public static final moduleRegistry:Map<String, Module> = [];
	static final folderCache:Map<String, Array<String>> = new Map();

	public static function clearCache():Void {
		moduleRegistry.clear();
		folderCache.clear();
	}

	public static function getOrScanFolder(dir:String):Array<String> {
		if (folderCache.exists(dir))
			return folderCache.get(dir);

		final result:Array<String> = [];
		for (file in sys.FileSystem.readDirectory(dir)) {
			final ext = Path.extension(file);
			if (ext == 'hx' || ext == 'hxc' #if LUA_ALLOWED || ext == 'lua' #end)
				result.push(dir + '/' + file);
		}

		folderCache.set(dir, result);
		return result;
	}

	public static function loadModule(filePath:String, ?knownPath:String):Null<Module> {
		if (moduleRegistry.exists(filePath))
			return moduleRegistry.get(filePath);

		final content = try {
			File.getContent(filePath);
		} catch (e) {
			Console.log('[ScriptModule] Could not read $filePath: ${e.message}');
			return null;
		}

		final cleanContent = scanAndLoadImports(content, filePath);
		final fileName = Path.withoutDirectory(Path.withoutExtension(filePath));
		final pack = derivePackage(filePath);

		final mod = new Module(cleanContent, fileName, pack, filePath);
		mod.onParsingError = error -> Console.log('[$fileName] Parse error: ${error.message}');
		mod.onProgramError = error -> Console.log('[$fileName] Runtime error: ${error.message}');

		moduleRegistry.set(filePath, mod);
		globalEnv.addModule(mod);

		mod.init(globalEnv);
		mod.start(globalEnv);
		mod.startTypes(globalEnv);

		for (_ => type in mod.types)
			globalEnv.variables.set(type.name, type);

		Console.log('ScriptModule: module loaded: $filePath');
		return mod;
	}

	public static function scanAndLoadImports(content:String, originPath:String):String {
		final reg = ~/^[ \t]*import\s+([\w.]+)(\.\*)?;[ \t]*(\r?\n)?/gm;

		return reg.map(content, function(r) {
			final importPath = r.matched(1);
			final filePath = globalEnv.importPathToFile(importPath);
			if (filePath != null && Paths.exists(filePath)) {
				if (!moduleRegistry.exists(filePath))
					loadModule(filePath, importPath);
				return '';
			}
			return r.matched(0);
		});
	}

	public static function compileModulesIfAvailable():Void {
		#if hxscript_cppia
		if (Compiler.available) {
			final mods = [for (_ => m in moduleRegistry) m];
			if (mods.length > 0)
				Compiler.compile(globalEnv, mods);
		}
		#end
	}

	static function derivePackage(filePath:String):Array<String> {
		final base = Library.baseFolder + '/';
		var rel = filePath.startsWith(base) ? filePath.substr(base.length) : filePath;

		if (ModsRegistry.currentMod != null) {
			final modBase = Library.modsFolder + '/' + ModsRegistry.currentMod + '/';
			if (filePath.startsWith(modBase))
				rel = filePath.substr(modBase.length);
		}

		final parts = Path.withoutExtension(rel).split('/');
		parts.pop();
		return parts.filter(p -> p.length > 0);
	}
}
