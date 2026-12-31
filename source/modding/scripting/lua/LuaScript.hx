package modding.scripting.lua;

import haxe.io.Path;
import cpp.Function;
import cpp.RawPointer;
import hxluajit.Lua;
import hxluajit.LuaL;
import hxluajit.Types;
import hxluajit.wrapper.LuaConverter;
import hxluajit.wrapper.LuaError;
import hxluajit.wrapper.LuaFunction;
import hxluajit.wrapper.LuaUtils;

@:allow(modding.scripting.lua.LuaBridge)
class LuaScript {
	public var vm:RawPointer<Lua_State>;
	public final path:String;
	public final name:String;
	public var lastModified:Float;

	var target:Dynamic;

	static final scripts:Map<Int, LuaScript> = [];
	static var nextId:Int = 0;

	final id:Int = nextId++;

	final refs:Map<Int, Dynamic> = [];
	var nextRef:Int = 0;

	static final PRELUDE = '
	local ids = setmetatable({}, { __mode = "k" })
	local call, get, set, free = __hx_call, __hx_get, __hx_set, __hx_free
	local wrap, pack
	local meta = {}

	local function proxy(id, owner, isFn)
		local p = newproxy(true)
		local m = getmetatable(p)
		for k, v in pairs(meta) do m[k] = v end
		ids[p] = { id = id, owner = owner, isFn = isFn }
		m.__gc = function() free(id) end
		return p
	end

	function wrap(v, owner)
		if type(v) == "table" and v.__ref then return proxy(v.__ref, owner, v.__fn) end
		return v
	end

	function pack(v, seen)
		if ids[v] then return { __ref = ids[v].id } end
		if type(v) == "function" then
			return function(...)
				local a, n = { ... }, select("#", ...)
				for i = 1, n do a[i] = wrap(a[i]) end
				return pack(v(unpack(a, 1, n)))
			end
		end
		if type(v) ~= "table" then return v end
		local out = {}
		for k, x in pairs(v) do out[k] = pack(x) end
		return out
	end

	local function packAll(...)
		local a, n = { ... }, select("#", ...)
		for i = 1, n do a[i] = pack(a[i]) end
		return unpack(a, 1, n)
	end

	meta.__index = function(p, k) return wrap(get(ids[p].id, k), p) end
	meta.__newindex = function(p, k, v) set(ids[p].id, k, pack(v)) end
	meta.__tostring = function(p) return __hx_str(ids[p].id) end
	meta.__len = function(p) return __hx_len(ids[p].id) end
	meta.__call = function(p, ...)
		local info = ids[p]
		local first = ...
		if info.owner and ids[first] and ids[first] == ids[info.owner] then
			return wrap(call(info.id, packAll(select(2, ...))))
		end
		return wrap(call(info.id, packAll(...)))
	end

	function import(path, alias)
		local class = wrap(__hx_import(path))
		if class then
			rawset(_G, alias or path:match("[^.]+$"), class)
		else
			print("Lua -> import: not exist " .. path)
		end
		return class
	end

	function __set(key, v) rawset(_G, key, wrap(v)) end
	function __has(key) return type(rawget(_G, key)) == "function" end
	function __dispatch(key, ...)
		local a, n = { ... }, select("#", ...)
		for i = 1, n do a[i] = wrap(a[i]) end
		return pack(rawget(_G, key)(unpack(a, 1, n)))
	end

	setmetatable(_G, { __index = function(_, k)
		local game = rawget(_G, "game")
		if game then return game[k] end
	end })
	';

	public function new(path:String, target:Dynamic) {
		this.path = path;
		this.name = Path.withoutDirectory(path);
		this.target = target;
		lastModified = sys.FileSystem.stat(path).mtime.getTime();
		LuaError.errorHandler = msg -> Console.log('Lua -> $msg', true);
	}

	public function start(vars:Map<String, Dynamic>):Void {
		vm = LuaL.newstate();
		LuaL.openlibs(vm);

		scripts.set(id, this);
		for (fnName in [
			"__hx_get",
			"__hx_set",
			"__hx_call",
			"__hx_free",
			"__hx_str",
			"__hx_len",
			"__hx_import"
		]) {
			Lua.pushinteger(vm, id);
			Lua.pushstring(vm, fnName);
			Lua.pushcclosure(vm, Function.fromStaticFunction(LuaBridge.handler), 2);
			Lua.setglobal(vm, fnName);
		}

		run(LuaL.dostring(vm, PRELUDE));

		for (cls in modding.scripting.ImportsGlobals.hxClassPaths) {
			final found = resolve(cls);
			if (found != null)
				set(cls.substr(cls.lastIndexOf('.') + 1), found);
		}
		for (key => value in hxscript.Config.globalVariables)
			set(key, value);

		for (key => value in vars)
			set(key, value);

		set("game", target);
		set("switchTo", switchTo);

		final code = readSource();
		var status = LuaL.loadbuffer(vm, code, haxe.io.Bytes.ofString(code).length, "@" + name);
		if (status == Lua.OK)
			status = Lua.pcall(vm, 0, 0, 0);
		run(status);
	}

	function readSource():String {
		var code = sys.io.File.getContent(path);
		if (code.charCodeAt(0) == 0xFEFF)
			code = code.substr(1);

		final imports = ~/^([ \t]*)import[ \t]+([A-Za-z_][\w.]*)(?:[ \t]+as[ \t]+(\w+))?[ \t]*;?[ \t]*(\r?)$/gm;
		return imports.map(code, r -> {
			final alias = r.matched(3) == null ? "" : ', "${r.matched(3)}"';
			return '${r.matched(1)}import("${r.matched(2)}"$alias)${r.matched(4)}';
		});
	}

	static function resolve(cls:String):Dynamic {
		var found:Dynamic = Type.resolveClass(cls);
		if (found == null)
			found = Type.resolveEnum(cls);

		if (found != null)
			return found;

		final parts = cls.split('.');
		if (parts.length > 1)
			parts.splice(parts.length - 2, 1);

		final path = parts.join('.');
		found = Type.resolveClass(path);
		return found != null ? found : Type.resolveEnum(path);
	}

	static function switchTo(cls:String):Void {
		final type = Type.resolveClass(cls);
		if (type == null) {
			Console.log('Lua -> switchTo: not exist $cls', true);
			return;
		}
		MusicBeatState.switchState(() -> cast Type.createInstance(type, []));
	}

	function native(fnName:String, args:Array<Dynamic>):Dynamic {
		switch (fnName) {
			case "__hx_get":
				return hxGet(Std.int(args[0]), args[1]);
			case "__hx_set":
				hxSet(Std.int(args[0]), args[1], args[2]);
			case "__hx_call":
				return hxCall(args);
			case "__hx_free":
				refs.remove(Std.int(args[0]));
			case "__hx_str":
				return Std.string(refs.get(Std.int(args[0])));
			case "__hx_len":
				return Reflect.getProperty(refs.get(Std.int(args[0])), "length");
			case "__hx_import":
				return encode(resolve(args[0]));
		}
		return null;
	}

	function run(status:Int):Void {
		if (status != Lua.OK) {
			final error:String = Lua.tostring(vm, -1);
			Console.log('Lua -> $error', true);
		}
		Lua.settop(vm, 0);
	}

	function encode(value:Dynamic):Dynamic {
		switch (Type.typeof(value)) {
			case TNull | TInt | TFloat | TBool | TClass(String):
				return value;
			default:
				final id = nextRef++;
				refs.set(id, value);
				return {__ref: id, __fn: Reflect.isFunction(value)};
		}
	}

	// Lua -> Haxe
	function decode(value:Dynamic):Dynamic {
		if (Std.isOfType(value, LuaFunction)) {
			final fn:LuaFunction = value;
			return Reflect.makeVarArgs(args -> {
				if (vm == null)
					return null;
				final results = fn.call([
					for (arg in args)
						encode(arg)
				]);
				return results.length > 0 ? decode(results[results.length - 1]) : null;
			});
		}
		if (Std.isOfType(value, Array))
			return [
				for (item in (value : Array<Dynamic>))
					decode(item)
			];

		switch (Type.typeof(value)) {
			case TObject:
				if (Reflect.hasField(value, "__ref"))
					return refs.get(Std.int(Reflect.field(value, "__ref")));
				final out:Dynamic = {};
				for (field in Reflect.fields(value))
					Reflect.setField(out, field, decode(Reflect.field(value, field)));
				return out;
			case TFloat | TInt:
				final n:Float = value;
				if (n > 2147483647.0 && n <= 4294967295.0 && n == Math.ffloor(n))
					return Std.int(n - 4294967296.0);
				return value;
			default:
				return value;
		}
	}

	function hxGet(id:Int, key:Dynamic):Dynamic {
		final obj:Dynamic = refs.get(id);
		if (Std.isOfType(obj, Array) && !Std.isOfType(key, String))
			return encode((obj : Array<Dynamic>)[Std.int(key)]);

		final value:Dynamic = Reflect.getProperty(obj, key);
		if (value == null && key == "new" && Std.isOfType(obj, Class))
			return encode(Reflect.makeVarArgs(args -> Type.createInstance(obj, args)));
		return encode(value);
	}

	function hxSet(id:Int, key:Dynamic, value:Dynamic):Void {
		final obj:Dynamic = refs.get(id);
		if (Std.isOfType(obj, Array) && !Std.isOfType(key, String)) {
			(obj : Array<Dynamic>)[Std.int(key)] = decode(value);
		}
		else {
			Reflect.setProperty(obj, key, decode(value));
		}
	}

	function hxCall(args:Array<Dynamic>):Dynamic {
		final fn:Dynamic = refs.get(Std.int(args.shift()));
		return encode(Reflect.callMethod(null, fn, [
			for (arg in args)
				decode(arg)
		]));
	}

	public function set(key:String, value:Dynamic):Void {
		if (vm != null)
			LuaUtils.callFunctionByName(vm, "__set", [key, encode(value)]);
	}

	public function has(funcName:String):Bool {
		if (vm == null)
			return false;
		final results = LuaUtils.callFunctionByName(vm, "__has", [funcName]);
		return results.length > 0 && results[results.length - 1] == true;
	}

	public function call(funcName:String, args:Array<Dynamic>):Dynamic {
		if (!has(funcName))
			return null;

		final input:Array<Dynamic> = [funcName];
		for (arg in args)
			input.push(encode(arg));

		final results = LuaUtils.callFunctionByName(vm, "__dispatch", input);
		return results.length > 0 ? decode(results[results.length - 1]) : null;
	}

	public function destroy():Void {
		if (vm != null) {
			final state = vm;
			vm = null;

			Lua.close(state);
			scripts.remove(id);
		}
		refs.clear();
		target = null;
	}
}

@:access(modding.scripting.lua.LuaScript)
private class LuaBridge {
	public static function handler(L:RawPointer<Lua_State>):Int {
		final script = LuaScript.scripts.get(Std.int(Lua.tointeger(L, Lua.upvalueindex(1))));

		final fnName:String = Lua.tostring(L, Lua.upvalueindex(2));

		final args:Array<Dynamic> = [
			for (i in 0...Lua.gettop(L))
				LuaConverter.fromLua(L, i + 1)
		];

		try {
			final result:Dynamic = script.native(fnName, args);
			if (result == null)
				return 0;
			LuaConverter.toLua(L, result);
			return 1;
		} catch (e:haxe.Exception)
			LuaL.error(L, '$fnName: ${e.message}');

		return 0;
	}
}
