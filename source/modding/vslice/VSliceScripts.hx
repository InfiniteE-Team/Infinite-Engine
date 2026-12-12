package modding.vslice;

import sys.FileSystem;
import funkin.play.event.SongEvent;
import modding.scripting.ScriptModule;
import funkin.play.character.BaseCharacter;
import funkinIE.game.objects.sprites.Character;
import funkinIE.game.controllers.events.EventManager.EventSchema;

typedef ScriptEntry = {
	path:String,
	className:String,
	base:String
};

class VSliceScripts {
	static var index:Map<String, ScriptEntry> = null;
	static var classes:Map<String, ScriptEntry> = null;
	static var indexedMod:String = null;
	static var reported:Map<String, Bool> = new Map();
	static var schemaCache:{mod:String, list:Array<EventSchema>} = null;

	static function find(kind:String, id:String):Null<ScriptEntry> {
		if (indexedMod != VSlice.modRoot()) {
			indexedMod = VSlice.modRoot();
			index = new Map();
			classes = new Map();
			scan(indexedMod);
		}
		return index.get('$kind:$id');
	}

	static function kindOf(base:String):Null<String> {
		return switch (base) {
			case 'Stage' | 'Song' | 'Module':
				base.toLowerCase();
			case 'SongEvent':
				'event';
			default:
				StringTools.endsWith(base, 'Character') ? 'character' : null;
		}
	}

	static function scan(dir:String):Void {
		if (!Paths.exists(dir))
			return;
		for (f in FileSystem.readDirectory(dir)) {
			var path = '$dir/$f';
			if (FileSystem.isDirectory(path)) {
				scan(path);
				continue;
			}
			if (!StringTools.endsWith(f, '.hxc') && !(path.indexOf('/source/') >= 0 && StringTools.endsWith(f, '.hx')))
				continue;
			if (!CLASS_DECL.match(InfiniteUtil.readText(path)))
				continue;

			var entry:ScriptEntry = {path: path, className: CLASS_DECL.matched(1), base: CLASS_DECL.matched(2) ?? ''};
			classes.set(entry.className, entry);
			var kind = kindOf(entry.base);
			if (kind == null)
				continue;

			if (SUPER_CALL.match(CLASS_DECL.matchedRight())) {
				var id = SUPER_CALL.matched(1);
				if (kind == 'song' && VARIATION.match(SUPER_CALL.matchedRight().substr(0, 80)))
					id += ':' + VARIATION.matched(1);
				index.set('$kind:$id', entry);
			} else if (kind == 'module')
				index.set('module:${entry.className}', entry);
		}
	}

	static function eachMatch(r:EReg, text:String, f:EReg->Void):Void {
		while (r.match(text)) {
			f(r);
			text = r.matchedRight();
		}
	}

	static function isDeclared(src:String, name:String):Bool {
		return new EReg('\\b(?:var|final|function)\\s+$name\\b|[(,]\\s*\\??$name\\s*[:,)=]|\\bfor\\s*\\(\\s*$name\\b|\\b$name\\s*->', '').match(src);
	}

	static function load<T>(kind:String, id:String, base:Class<Dynamic>):Null<T> {
		var entry = find(kind, id);
		if (entry == null)
			return null;

		var main = moduleOf(entry, base);
		try {
			var env = new hxscript.Environment();
			for (k => v in ScriptModule.globalEnv.variables)
				env.variables.set(k, v);

			var nullVars:Array<String> = [];

			eachMatch(new EReg(MISSING_TAG + 'import\\s+[\\w.]*?(\\w+)\\s*;', ''), main.src, m -> nullVars.push(m.matched(1)));

			if (!classes.exists(entry.base))
				nullVars = nullVars.concat(undeclared(main.src, base));
			for (name in nullVars)
				if (!env.variables.exists(name))
					env.variables.set(name, null);

			env.addModule(main.module);
			for (dep in dependencies(main.src, entry.className))
				env.addModule(dep);
			env.start();

			var type = env.resolve(main.typeName);
			if (type is hxscript.types.ScriptedClass)
				return cast(type, hxscript.types.ScriptedClass).typeCreateInstance([]);

			Console.log('[V-Slice] ${entry.path} has no class ${main.typeName}', true);
		} catch (e:Dynamic) {
			Console.log('[V-Slice] could not build ${entry.path}: $e', true);
		}
		return null;
	}

	static function loadAll<T>(kind:String, base:Class<Dynamic>):Array<{id:String, script:T}> {
		find('', '');
		var list = [];
		for (key in index.keys())
			if (StringTools.startsWith(key, '$kind:')) {
				var id = key.substr(kind.length + 1);
				var script:T = load(kind, id, base);
				if (script != null)
					list.push({id: id, script: script});
			}
		return list;
	}

	// Polymod turns an assignment to an undeclared name into a variable, hxscript throws instead - JloorDev
	static function undeclared(src:String, base:Class<Dynamic>):Array<String> {
		var fields = base != null ? Type.getInstanceFields(base) : [];
		var found:Array<String> = [];

		eachMatch(~/(?:^|[;{}])\s*([a-z_]\w*)\s*=(?![=>])/m, src, m -> {
			var name = m.matched(1);
			if (!found.contains(name) && !fields.contains(name) && !fields.contains('set_$name') && !isDeclared(src, name))
				found.push(name);
		});

		return found;
	}

	// hxscript returns a reference for a parent property used without this, so scrollFactor.set() breaks - JloorDev
	static function qualifyParentFields(src:String, base:Null<Class<Dynamic>>):String {
		var decl = ~/\bclass\s+\w+\s+extends\s+(\w+)/;
		if (!decl.match(src) || decl.matchedRight().indexOf('class ') != -1)
			return src;
		if (base == null) {
			var imported = new EReg('import\\s+([\\w.]*\\b${decl.matched(1)})\\s*;', '');
			base = imported.match(src) ? Type.resolveClass(imported.matched(1)) : null;
		}
		if (base == null)
			return src;

		for (name in Type.getInstanceFields(base)) {
			if (StringTools.startsWith(name, 'get_') || StringTools.startsWith(name, 'set_'))
				continue;
			var bare = new EReg('(?<![\\w."])$name(\\s*\\.\\s*\\w)', 'g');
			if (bare.match(src) && !isDeclared(src, name))
				src = bare.replace(src, 'this.$name$1');
		}
		return src;
	}

	static function moduleOf(entry:ScriptEntry, base:Null<Class<Dynamic>>):{module:hxscript.Module, typeName:String, src:String} {
		var src = InfiniteUtil.readText(entry.path);
		// hxscript only finds types whose name starts with a capital letter - JloorDev
		var typeName = entry.className.charAt(0).toUpperCase() + entry.className.substr(1);
		if (typeName != entry.className)
			src = new EReg('class\\s+${entry.className}\\b', '').replace(src, 'class $typeName');
		src = prepareScript(src, base);
		reportMissingApi(src, entry.path);
		return {module: new hxscript.Module(src, typeName, [], entry.path), typeName: typeName, src: src};
	}

	static function reportMissingApi(src:String, path:String):Void {
		var check = (cls:Class<Dynamic>, member:String, isStatic:Bool) -> {
			var name = Type.getClassName(cls);
			var fields = isStatic ? Type.getClassFields(cls) : Type.getInstanceFields(cls);
			if (fields.contains(member) || fields.contains('get_$member') || fields.contains('set_$member') || reported.exists('$name.$member'))
				return;
			reported.set('$name.$member', true);
			Console.log('[V-Slice] ${haxe.io.Path.withoutDirectory(path)} uses $name.$member, the engine does not have it yet', true);
		};

		eachMatch(~/funkin\.play\.PlayState\.instance\??\.(\w+)/, src, m -> check(funkin.play.PlayState, m.matched(1), false));
		eachMatch(~/\bcurrentStage\??\.(\w+)/, src, m -> check(funkin.play.stage.Stage, m.matched(1), false));
		eachMatch(~/\b(funkin(?:\.[a-z]\w*)*\.[A-Z]\w*)\.([a-z]\w*)\s*\(/, src, m -> {
			var cls = Type.resolveClass(m.matched(1));
			if (cls != null)
				check(cls, m.matched(2), true);
		});
	}

	static function baseClassOf(base:String):Null<Class<Dynamic>> {
		return switch (base) {
			case 'Stage':
				funkin.play.stage.Stage;
			case 'Song':
				funkin.play.song.Song;
			case 'FunkinSprite':
				funkin.graphics.FunkinSprite;
			case 'Module':
				funkin.modding.module.Module;
			case 'SongEvent':
				SongEvent;
			default:
				StringTools.endsWith(base, 'Character') ? BaseCharacter : null;
		}
	}

	static function dependencies(src:String, self:String):Array<hxscript.Module> {
		var modules:Array<hxscript.Module> = [];
		var seen = [self];
		var pending = [src];
		while (pending.length > 0) {
			var text = pending.pop();
			for (name => dep in classes) {
				if (seen.contains(name) || !new EReg('\\b$name\\b', '').match(text))
					continue;
				if (dep.base != '' && baseClassOf(dep.base) == null && !StringTools.startsWith(dep.base, 'Flx'))
					continue;
				seen.push(name);
				try {
					var m = moduleOf(dep, baseClassOf(dep.base));
					modules.push(m.module);
					pending.push(m.src);
				} catch (e:Dynamic) {
					Console.log('[V-Slice] could not read ${dep.path}: $e', true);
				}
			}
		}
		return modules;
	}

	static function ensurePlayState():Void
		funkin.play.PlayState.instance ??= new funkin.play.PlayState(null, funkinIE.game.PlayState.instance?.songFolder ?? Paths.currentSong);

	public static function loadStageScript(host:funkinIE.game.objects.sprites.Stage, stageId:String):Null<funkin.play.stage.Stage> {
		var stage:funkin.play.stage.Stage = load('stage', stageId, funkin.play.stage.Stage);
		if (stage == null)
			return null;
		stage.host = host;
		ensurePlayState();
		funkin.play.PlayState.instance.currentStage = stage;
		return stage;
	}

	public static function loadSongScript(songId:String):Null<funkin.play.song.Song>
		return load('song', songId, funkin.play.song.Song);

	public static function loadModules():Array<funkin.modding.module.Module> {
		var modules = [];
		for (m in loadAll('module', funkin.modding.module.Module)) {
			var module:funkin.modding.module.Module = m.script;
			module.moduleId ??= m.id;
			modules.push(module);
		}
		modules.sort((a, b) -> a.priority - b.priority);
		return modules;
	}

	public static function loadEvents():Map<String, SongEvent> {
		var events:Map<String, SongEvent> = new Map();
		for (e in loadAll('event', SongEvent)) {
			var event:SongEvent = e.script;
			events.set(event.id, event);
		}
		return events;
	}

	public static function eventSchemas():Array<EventSchema> {
		if (!VSlice.isActive())
			return [];
		if (schemaCache != null && schemaCache.mod == VSlice.modRoot())
			return schemaCache.list;

		var list = [];
		for (id => event in loadEvents()) {
			var raw:Dynamic = null;
			try {
				raw = event.getEventSchema();
			} catch (e:Dynamic) {
				Console.log('[V-Slice] $id.getEventSchema failed: $e', true);
			}
			var fields:Array<Dynamic> = raw == null ? [] : (Std.isOfType(raw, Array) ? raw : (raw.fields ?? []));
			list.push({
				name: id,
				fields: [
					for (f in fields)
						{
							key: f.name,
							kind: switch (f.type) {
								case 'integer' | 'float': 'float';
								case 'bool': 'bool';
								default: 'text';
							},
							step: f.step ?? (f.type == 'integer' ? 1.0 : 0.1),
							min: f.min,
							max: f.max,
							def: f.defaultValue
						}
				]
			});
		}
		schemaCache = {mod: VSlice.modRoot(), list: list};
		return list;
	}

	public static function attachCharacter(host:Character):BaseCharacter {
		var shim:BaseCharacter = load('character', host.curCharacter, funkin.play.character.MultiAnimateAtlasCharacter);
		shim ??= new BaseCharacter(host.curCharacter);
		shim.host = host;
		shim._data = FormatJson.readJson(Paths.getPath('game/characters/${host.curCharacter}/${host.curCharacter}', 'json'));
		ensurePlayState();
		return shim;
	}

	static function prepareScript(src:String, base:Null<Class<Dynamic>>):String {
		var importLine = ~/^\s*import\s+([\w.]+)(?:\s+(?:as|in)\s+(\w+))?\s*;/;
		var lines = src.split('\n');
		var dynamicTypes = DYNAMIC_TYPES.copy();
		var shortName = () -> importLine.matched(2) ?? importLine.matched(1).split('.').pop();

		for (i in 0...lines.length) {
			if (~/^\s*package\s+[\w.]*\s*;/.match(lines[i]))
				lines[i] = '// ' + lines[i];
			if (!importLine.match(lines[i]))
				continue;
			if (StringTools.startsWith(importLine.matched(1), 'funkin.'))
				dynamicTypes.push(shortName());

			var parts = importLine.matched(1).split('.');
			if (parts.length > 2 && !typeKnown(importLine.matched(1)) && ~/^[A-Z]/.match(parts[parts.length - 2])) {
				var flat = parts.slice(0, parts.length - 2).concat([parts[parts.length - 1]]).join('.');
				if (typeKnown(flat)) {
					lines[i] = StringTools.replace(lines[i], importLine.matched(1), flat);
					importLine.match(lines[i]);
				}
			}

			var path = importLine.matched(1);
			if (path == 'openfl.utils.AssetType' || path == 'openfl.utils.Assets' || !typeKnown(path)) {
				lines[i] = MISSING_TAG + lines[i];
				dynamicTypes.push(shortName());
			}
		}

		// Polymod accepts base hooks without override and with any param types, hxscript does not - JloorDev
		var baseFields = base != null ? Type.getInstanceFields(base) : null;
		var funcName = ~/^\s*(?:(?:public|private|static|inline|override|dynamic)\s+)*function\s+(\w+)/;
		var overrideWord = ~/\boverride\s+/;
		for (i in 0...(base != null ? lines.length : 0)) {
			var classLine = ~/\bclass\s+\w+\s+extends\s+(\w+)/;
			if (classLine.match(lines[i])) {
				var other = baseClassOf(classLine.matched(1));
				baseFields = other != null ? Type.getInstanceFields(other) : null;
				continue;
			}
			if (baseFields == null || !funcName.match(lines[i]))
				continue;

			var inBase = baseFields.contains(funcName.matched(1));
			if (inBase) {
				if (!overrideWord.match(lines[i]))
					lines[i] = ~/^(\s*)/.replace(lines[i], '$1override ');
				lines[i] = ~/(\bfunction\s+\w+\s*\()([^)]*)\)/.map(lines[i],
					m -> m.matched(1) + ~/(\w+)\s*:\s*[\w.<>]+/g.replace(m.matched(2), '$1:Dynamic') + ')');
			} else
				lines[i] = overrideWord.replace(lines[i], '');
		}

		src = 'import funkin.Paths; import funkin.Assets; import funkin.Preferences; ' + lines.join('\n');
		for (r in REWRITES)
			src = r.from.replace(src, r.to);
		src = qualifyParentFields(src, base);

		// hxscript won't set a function field back to null, the callback is already unhooked so that line is skipped - JloorDev
		eachMatch(~/\bvar\s+(\w+)\s*:\s*\(?[\w<>?, ]*\)?\s*->[^;=]*;/, src,
			m -> src = new EReg('\\b${m.matched(1)}\\s*=\\s*null\\s*;', 'g').replace(src, '{}'));

		for (r in LATE_REWRITES)
			src = r.from.replace(src, r.to);

		if (classes != null && classes.keys().hasNext()) {
			var names = [for (k in classes.keys()) k].join('|');
			src = new EReg('\\bcast\\s*\\(([^,()]+),\\s*(?:$names)\\s*\\)', 'g').replace(src, '(cast $1)');
		}

		var typeNames = '(\\w*ScriptEvent|${dynamicTypes.join('|')})\\b(?!\\s*[.(])';
		var inSignature = new EReg(':\\s*$typeNames', 'g');
		var inVar = new EReg('(\\b(?:var|final)\\s+\\w+\\s*):\\s*$typeNames', 'g');
		src = [
			for (line in src.split('\n'))
				~/\bfunction\b|\bcatch\s*\(/.match(line) ? inSignature.replace(line, ':Dynamic') : inVar.replace(line, '$1:Dynamic')
		].join('\n');

		// hxscript prefers the engine class for short names like Paths or PlayState, even with the funkin import - JloorDev
		var qualified:Array<String> = [];

		eachMatch(~/(?:^|;)\s*import\s+(funkin(?:\.\w+)*)\.(\w+)\s*;/m, src, m -> {
			var name = m.matched(2);
			if (qualified.contains(name))
				return;
			qualified.push(name);
			var full = m.matched(1) + '.' + name;
			src = new EReg('(^|[^\\w.])$name(\\s*\\.)', 'gm').replace(src, '$1$full$2');
			src = new EReg('\\bnew\\s+$name\\s*\\(', 'g').replace(src, 'new $full(');
		});

		return src;
	}

	static function typeKnown(path:String):Bool {
		if (Type.resolveClass(path) != null || Type.resolveEnum(path) != null)
			return true;
		try {
			return hxscript.types.TypeTools.listTypesEx(path, false, true, [hxscript.types.TypeCollection.main]) != null;
		} catch (e:Dynamic) {
			return false;
		}
	}

	// regex transcripters hxscript
	static final CLASS_DECL = ~/class\s+(\w+)(?:\s+extends\s+([\w.]+))?/;
	static final SUPER_CALL = ~/super\s*\(\s*["']([^"']+)["']/;
	static final VARIATION = ~/variation\s*:\s*["']([^"']+)["']/;
	static final MISSING_TAG = '// no V-Slice API for this yet: ';

	static final DYNAMIC_TYPES = [
		'ScriptEvent',
		'FunkinSound',
		'Stage',
		'Song',
		'BaseCharacter',
		'Character',
		'SparrowCharacter',
		'MultiSparrowCharacter',
		'PackerCharacter',
		'AnimateAtlasCharacter',
		'MultiAnimateAtlasCharacter',
		'FunkinSprite',
		'Bopper',
		'CharacterType'
	];

	static final REWRITES:Array<{from:EReg, to:String}> = [
		{from: ~/\bnew\s+FlxSprite\s*\(/g, to: 'new funkin.graphics.FunkinSprite('},
		{from: ~/\bnew\s+FlxBackdrop\s*\(/g, to: 'new funkin.compat.LegacyBackdrop('},
		{from: ~/\bAssetType\.([A-Z_]+)/g, to: '"$1"'},
		{from: ~/\bFlxKey\.fromString\s*\(/g, to: 'funkin.compat.FlxCompat.fromString('},
		{from: ~/\bFlxG\.switchState\s*\(/g, to: 'funkin.compat.FlxCompat.switchState('},
		{from: ~/\bFlxG\.sound\.music\b(?!\s*=[^=])/g, to: 'funkin.compat.FlxCompat.music'},
		{from: ~/\bFlxG\.keys\.(anyJustPressed|anyPressed|anyJustReleased)\s*\(/g, to: 'funkin.compat.FlxCompat.$1('},
		{from: ~/(?<![\w.?])((?!this\b)\w+(?:\.\w+)*)\??\.zIndex\s*=(?!=)\s*([^;]+);/g, to: 'funkin.compat.FlxCompat.setZIndex($1, $2);'},
		{from: ~/\bthis\.superClass\b/g, to: 'this'}
	];

	static final LATE_REWRITES:Array<{from:EReg, to:String}> = [
		{from: ~/\bprivate\s+(var|final|function|static|inline|override)\b/g, to: 'public $1'},
		{from: ~/(^|[^.\w])animation\.(addBySymbol|addBySymbolIndices|addByFrameLabel|addByFrameLabelIndices|addByTimeline)\b/gm, to: '$1this.anim.$2'},
		{from: ~/\.animation\.(addBySymbol|addBySymbolIndices|addByFrameLabel|addByFrameLabelIndices|addByTimeline)\b/g, to: '.anim.$1'},
		{from: ~/\bnew\s+FlxSpriteElement\s*\(/g, to: 'new funkin.compat.SpriteElement('},
		{from: ~/\bextends\s+(?:flixel\.addons\.display\.)?FlxRuntimeShader\b/g, to: 'extends funkin.graphics.shaders.RuntimeShader'},
		{
			from: ~/\bvar\s+(\w+)\s*:\s*FlxSprite\s*=\s*(?:funkin\.play\.)?PlayState\.instance\??\.(opponentStrumline|playerStrumline)/g,
			to: 'var $1:Dynamic = funkin.play.PlayState.instance?.$2'
		}
	];
}
