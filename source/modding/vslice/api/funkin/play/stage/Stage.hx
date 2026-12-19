package funkin.play.stage;

import flixel.FlxBasic;
import funkinIE.game.objects.sprites.Character;

@:scriptable
class Stage {
	public var stageId:String;
	public var id(get, never):String;
	public var host:funkinIE.game.objects.sprites.Stage;

	function get_id():String
		return stageId;

	public function new(id:String) {
		stageId = id;
	}

	public var namedProps(get, never):Array<Dynamic>;

	function get_namedProps():Array<Dynamic> {
		if (host == null)
			return [];
		return [for (_ => obj in host.objectMap) obj];
	}

	/**
	 * Retrieve a list of all the asset paths required to load the stage.
	 *
	 * If you have a scripted class which initializes sprites, or plays sounds or something,
	 * make sure you add them here so they get cached in the loading screen.
	 *
	 * @param type The type of asset to query
	 * @param entryId The stage ID, used to look up the specific assets.
	 * @param params The entry parameters, if any.
	 * @return An array of asset paths, or empty if no assets of that type are required.
	 */
	public static function queryAssets(type:String, entryId:String, ?params:Dynamic):Array<String> {
		var results:Array<String> = [];
		if (entryId == null || entryId == '')
			return results;

		var kind:String = type != null ? type.toLowerCase() : '';
		var props:Array<Dynamic> = params != null ? (Reflect.field(params, 'props') ?? params) : null;
		if (props == null)
			return results;

		inline function pushUnique(p:Null<String>):Void {
			if (p != null && p != '' && !results.contains(p))
				results.push(p);
		}

		for (prop in props) {
			var raw:String = prop?.assetPath ?? prop?.path;
			if (raw == null || raw == '')
				continue;

			var colon = raw.indexOf(':');
			var lib:Null<String> = colon > 0 ? raw.substr(0, colon) : null;
			var key:String = colon > 0 ? raw.substr(colon + 1) : raw;
			var animType:String = Std.string(prop?.animType ?? prop?.renderType ?? '').toLowerCase();

			switch (animType) {
				case 'sparrow':
					if (kind == 'image')
						pushUnique(funkin.Paths.findImages(lib, key, '.png'));
					if (kind == 'xml')
						pushUnique(funkin.Paths.findImages(lib, key, '.xml'));
				case 'packer':
					if (kind == 'image')
						pushUnique(funkin.Paths.findImages(lib, key, '.png'));
					if (kind == 'text' || kind == 'txt')
						pushUnique(funkin.Paths.findImages(lib, key, '.txt'));
				case 'animateatlas' | 'animate':
					var animJson = funkin.Paths.findImages(lib, key, '/Animation.json');
					if (animJson != null)
						pushUnique(haxe.io.Path.directory(animJson));
				default:
					if (kind == 'image' || kind == 'xml' || kind == 'json' || kind == 'text') {
						var ext = switch (kind) {
							case 'image': '.png';
							case 'xml': '.xml';
							case 'json': '.json';
							case 'text': '.txt';
							default: '';
						};
						pushUnique(funkin.Paths.findImages(lib, key, ext));
					}
			}
		}

		return results;
	}

	public function buildStage():Void {}

	public function add(obj:FlxBasic):FlxBasic {
		if (host != null)
			host.addScripted(obj);
		return obj;
	}

	public function remove(obj:FlxBasic):FlxBasic {
		if (host != null)
			host.remove(obj, true);
		return obj;
	}

	public function refresh():Void {
		if (host != null)
			host.sortByZ();
	}

	public function getNamedProp(name:String):Dynamic
		return host?.getObject(name);

	public function getBoyfriend():Dynamic
		return vsliceOf(host?.getCharacterByRole('bf'));

	public function getDad():Dynamic
		return vsliceOf(host?.getCharacterByRole('dad'));

	public function getGirlfriend():Dynamic
		return vsliceOf(host?.getCharacterByRole('gf'));

	public function getPlayer():Dynamic
		return getBoyfriend();

	public function getOpponent():Dynamic
		return getDad();

	public function getCharacter(id:String):Dynamic {
		for (role in ['bf', 'dad', 'gf']) {
			var c = host?.getCharacterByRole(role);
			if (c != null && c.curCharacter == id)
				return vsliceOf(c);
		}
		return null;
	}

	static function vsliceOf(c:Character):Dynamic
		return funkin.play.character.BaseCharacter.wrap(c);

	public function addCharacter(character:Dynamic, charType:String):Void {
		if (character == null)
			return;
		var c:Character = Std.isOfType(character,
			funkin.play.character.BaseCharacter) ? cast(character, funkin.play.character.BaseCharacter).host : Std.downcast(character, Character);
		if (host != null && c != null && !host.charLayer.members.contains(c))
			host.addExtraCharacter(c);
	}

	public function onCreate(e:Dynamic):Void {}

	public function onDestroy(e:Dynamic):Void {}

	public function onUpdate(e:Dynamic):Void {}

	public function update(elapsed:Float):Void {}

	public function onBeatHit(e:Dynamic):Void {}

	public function onStepHit(e:Dynamic):Void {}

	public function onCountdownStart(e:Dynamic):Void {}

	public function onCountdownStep(e:Dynamic):Void {}

	public function onCountdownEnd(e:Dynamic):Void {}

	public function onSongStart(e:Dynamic):Void {}

	public function onSongEnd(e:Dynamic):Void {}

	public function onSongRetry(e:Dynamic):Void {}

	public function onSongEvent(e:Dynamic):Void {}

	public function onSongLoaded(e:Dynamic):Void {}

	public function onNoteHit(e:Dynamic):Void {}

	public function onNoteMiss(e:Dynamic):Void {}

	public function onNoteIncoming(e:Dynamic):Void {}

	public function onNoteHoldDrop(e:Dynamic):Void {}

	public function onNoteGhostMiss(e:Dynamic):Void {}

	public function onPause(e:Dynamic):Void {}

	public function onResume(e:Dynamic):Void {}

	public function onGameOver(e:Dynamic):Void {}

	public function onStateChangeBegin(e:Dynamic):Void {}

	public function onStateChangeEnd(e:Dynamic):Void {}

	public function onSubStateOpenBegin(e:Dynamic):Void {}

	public function onSubStateOpenEnd(e:Dynamic):Void {}

	public function onSubStateCloseBegin(e:Dynamic):Void {}

	public function onSubStateCloseEnd(e:Dynamic):Void {}

	public function onFocusGained(e:Dynamic):Void {}

	public function onFocusLost(e:Dynamic):Void {}

	public function onScriptEvent(e:Dynamic):Void {}
}
