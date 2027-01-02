package funkinIE.game.controllers.events;

import core.schema.data.song.SongConfig;
import funkinIE.game.PlayState;
import core.schema.data.song.SongData.EventsData;
import funkinIE.game.objects.sprites.Character;
import modding.scripting.events.SongEvent;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

typedef EventField = {
	var key:String;
	var kind:String;
	var ?step:Float;
	var ?min:Float;
	var ?max:Float;
	var ?def:Dynamic;
	var ?maxLen:Int;
}

typedef EventSchema = {
	var name:String;
	var fields:Array<EventField>;
}

class EventManager {
	public static final schemas:Array<EventSchema> = [
		{
			name: 'Camera Follow',
			fields: [
				{key: 'char', kind: 'char'},
				{
					key: 'x',
					kind: 'float',
					step: 10,
					min: -5000,
					max: 5000,
					def: 0
				},
				{
					key: 'y',
					kind: 'float',
					step: 10,
					min: -5000,
					max: 5000,
					def: 0
				},
				{
					key: 'duration',
					kind: 'float',
					step: 1,
					min: 0,
					max: 256,
					def: 4
				},
				{key: 'ease', kind: 'text', def: 'CLASSIC'}
			]
		},
		{
			name: 'Center Camera',
			fields: [
				{key: 'char1', kind: 'char'},
				{key: 'char2', kind: 'char'},
				{key: 'isLock', kind: 'bool', def: false}
			]
		},
		{name: 'Change Character', fields: [{key: 'char', kind: 'char'}, {key: 'newCharacter', kind: 'charName'}]},
		{
			name: 'Change Scroll Speed',
			fields: [
				{
					key: 'speed',
					kind: 'float',
					step: 0.1,
					min: 0.5,
					max: 6,
					def: 1.5
				},
				{
					key: 'duration',
					kind: 'float',
					step: 1,
					min: 0,
					max: 256,
					def: 0
				},
				{key: 'ease', kind: 'text', def: 'linear'}
			]
		},
		{
			name: 'Change BPM',
			fields: [
				{
					key: 'bpm',
					kind: 'float',
					step: 1,
					min: 20,
					max: 400,
					def: 120
				}
			]
		},
		{name: 'Play Anim', fields: [{key: 'char', kind: 'char'}, {key: 'anim', kind: 'text', def: 'hey'}]},
		{
			name: 'Zoom Camera',
			fields: [
				{
					key: 'zoom',
					kind: 'float',
					step: 0.05,
					min: 0.1,
					max: 5,
					def: 1
				},
				{
					key: 'duration',
					kind: 'float',
					step: 1,
					min: 0,
					max: 256,
					def: 4
				},
				{key: 'ease', kind: 'text', def: 'expoOut'},
				{key: 'mode', kind: 'text', def: 'stage'}
			]
		},
		{name: 'Change Note Skin', fields: [{key: 'char', kind: 'char'}, {key: 'skin', kind: 'text', def: 'default'}]},
		{
			name: 'Play Video',
			fields: [
				{key: 'video', kind: 'text', def: ''},
				{key: 'camera', kind: 'text', def: 'other'}
			]
		},
		{
			name: 'Camera Bop',
			fields: [
				{
					key: 'rate',
					kind: 'float',
					step: 1,
					min: 0,
					max: 16,
					def: 4
				},
				{
					key: 'intensity',
					kind: 'float',
					step: 0.1,
					min: 0,
					max: 5,
					def: 1
				}
			]
		},
		{
			name: 'Subtitle',
			fields: [
				{
					key: 'text',
					kind: 'text',
					def: '',
					maxLen: 200
				},
				{
					key: 'seconds',
					kind: 'float',
					step: 0.5,
					min: 0,
					max: 60,
					def: 3
				}
			]
		}
	];

	public static function easeByName(name:String):Null<flixel.tweens.FlxEase.EaseFunction> {
		if (name == null)
			return flixel.tweens.FlxEase.linear;
		var f = Reflect.field(flixel.tweens.FlxEase, name);
		return Reflect.isFunction(f) ? f : null;
	}

	public static function schemaNames():Array<String> {
		return [for (t in allSchemas()) t.name];
	}

	public static function findSchema(name:String):EventSchema {
		for (t in allSchemas()) {
			if (t.name == name)
				return t;
		}
		return null;
	}

	static var extraCache:{mod:String, list:Array<EventSchema>} = null;

	// built-in events plus the ones the current mod brings -JloorDev
	public static function allSchemas():Array<EventSchema> {
		var mod = modding.mods.ModsRegistry.onMod ? modding.mods.ModsRegistry.currentMod : '';
		if (extraCache == null || extraCache.mod != mod) {
			var extra:Array<EventSchema> = [];
			var taken = [for (t in schemas) t.name];
			#if V_SLICE_SUPPORT
			for (t in modding.vslice.VSliceScripts.eventSchemas())
				if (!taken.contains(t.name)) {
					taken.push(t.name);
					extra.push(t);
				}
			#end
			var dirs = ['${core.assets.Library.baseFolder}/game/events'];
			if (mod != '')
				dirs.push('${core.assets.Library.modsFolder}/$mod/game/events');
			for (dir in dirs)
				if (Paths.exists(dir) && sys.FileSystem.isDirectory(dir))
					for (file in sys.FileSystem.readDirectory(dir)) {
						var name = haxe.io.Path.withoutExtension(file);
						var ext = haxe.io.Path.extension(file);
						if ((ext == 'hx' || ext == 'lua') && !taken.contains(name)) {
							taken.push(name);
							extra.push({name: name, fields: []});
						}
					}
			extraCache = {mod: mod, list: extra};
		}
		return schemas.concat(extraCache.list);
	}

	public static function defaultArgs(schema:EventSchema, chars:Array<String>, bpm:Float):Dynamic {
		var args:Dynamic = {};
		if (schema == null)
			return args;

		for (f in schema.fields) {
			var value:Dynamic = f.def;
			if (value == null) {
				switch (f.kind) {
					case 'char':
						value = chars.length > 0 ? chars[0] : '';
					case 'charName':
						value = 'bf';
					case 'float':
						value = 0.0;
					case 'bool':
						value = false;
					default:
						value = '';
				}
			}
			if (f.key == 'bpm')
				value = bpm;
			Reflect.setField(args, f.key, value);
		}
		return args;
	}

	#if HSCRIPT_ALLOWED
	var eventScripts:Map<String, ScriptHandler> = [];
	#end

	public var pendingEvents:Array<EventsData> = [];
	public var videos:SongVideos = new SongVideos();
	public var onEvent:(EventsData) -> Void = null;

	public function new() {}

	#if HSCRIPT_ALLOWED
	public function initEventScripts(events:Array<EventsData>):Void {
		var loadedScripts:Array<String> = [];
		for (event in events) {
			if (loadedScripts.contains(event.name))
				continue;
			var path = Paths.script('events/' + event.name);
			if (path == null || !Paths.exists(path)) {
				loadedScripts.push(event.name);
				continue;
			}
			var handler = new ScriptHandler(this);
			handler.load(path);
			handler.executeAll();
			handler.call('onCreate', []);
			eventScripts.set(event.name, handler);

			loadedScripts.push(event.name);
		}
	}
	#end

	public function loadEvents(events:Array<EventsData>) {
		pendingEvents = events.copy();
		pendingEvents.sort((a, b) -> Std.int(a.time - b.time));

		onEvent = handleEvent;
		videos.preload(events);

		#if HSCRIPT_ALLOWED
		initEventScripts(events);
		#end
	}

	public function triggerEvent(name:String, arguments:Dynamic, ?time:Float = 0):Void {
		var event:EventsData = {name: name, arguments: arguments, time: time};
		if (onEvent != null)
			onEvent(event);
	}

	function handleEvent(event:EventsData) {
		#if HSCRIPT_ALLOWED
		final script = @:privateAccess PlayState.instance?.script;
		if (script != null) {
			final ev = script.dispatch('onSongEvent', new SongEvent(event.name, event.arguments, event.time));
			if (ev.cancelled)
				return;
			event = {name: ev.name, arguments: ev.arguments, time: ev.time};
		}
		#end
		switch (event.name) {
			case 'Change Character':
				var charId:String = event.arguments.char;
				var newCharacter:String = event.arguments.newCharacter;
				if (charId == null || newCharacter == null) {
					Console.log('EventManager Change Character: "char" or "newCharacter" are missing from the arguments.');
					return;
				}
				var char = cast PlayState.instance.chars.get(charId);
				if (char == null) {
					Console.log('EventManager Change Character: char "$charId" not found');
					return;
				}
				if (char.curCharacter != newCharacter) {
					char.changeCharacter(newCharacter);
					PlayState.instance.applyStageProps(char, charId);
					var hud = PlayState.instance.controllerHUD;
					var icon = char.isPlayer ? hud.iconP1 : hud.iconP2;
					icon?.updateIcon(char.isPlayer, char.characterData, newCharacter);
				}
			case 'Camera Follow':
				var charId:String = event.arguments.char;
				var char:Character = charId != null && charId != '' ? cast PlayState.instance.chars.get(charId) : null;
				if (charId != null && charId != '' && char == null) {
					Console.log('EventManager Camera Follow char "$charId" not found');
					return;
				}
				var easeName:String = event.arguments.ease ?? 'CLASSIC';
				var steps:Float = event.arguments.duration ?? 4.0;
				PlayState.instance.cameraController.existsCamEvents = true;
				PlayState.instance.cameraController.focusOn(char, event.arguments.x ?? 0.0, event.arguments.y ?? 0.0, steps * RhythmCore.stepInMs / 1000,
					easeName == 'CLASSIC' ? null : easeByName(easeName), easeName == 'INSTANT');
			case 'Center Camera':
				var charId1:String = event.arguments.char1;
				var charId2:String = event.arguments.char2;
				var isLock:Bool = event.arguments.isLock;
				var char1 = cast PlayState.instance.chars.get(charId1);
				var char2 = cast PlayState.instance.chars.get(charId2);
				if (char1 == null)
					Console.log('EventManager Camera Follow char "$charId1" not found', true);
				if (char2 == null)
					Console.log('EventManager Camera Follow char "$charId2" not found', true);
				if (char1 == null || char2 == null)
					return;
				if (PlayState.instance.cameraController.existsCamEvents != true)
					PlayState.instance.cameraController.existsCamEvents = true;
				PlayState.instance.cameraController.centerCamera(char1, char2, isLock);
			case 'Change Scroll Speed':
				var rawSpeed = event.arguments.speed != null ? event.arguments.speed : event.arguments[0];
				var newSpeed:Float = Std.parseFloat(Std.string(rawSpeed));
				if (!Math.isNaN(newSpeed)) {
					if (event.arguments.duration == null)
						PlayState.instance.noteController.targetScrollSpeed = newSpeed;
					else {
						var steps:Float = event.arguments.duration;
						PlayState.instance.noteController.tweenScrollSpeed(newSpeed, steps * RhythmCore.stepInMs / 1000, easeByName(event.arguments.ease));
					}
				}
			case 'Change BPM':
				var newBPM:Float = event.arguments.bpm;
				if (!Math.isNaN(newBPM) && newBPM > 0) {
					PlayState.instance?.tracker?.onBpmChange();
					RhythmCore.changeBPM(newBPM);
				}
			case 'Play Anim':
				var charId = event.arguments.char;
				var animKey = event.arguments.anim;
				if (charId == null || animKey == null) {
					Console.log('EventManager Play Anim: "char" or "anim" are missing from the arguments', true);
					return;
				}
				var char = PlayState.instance.chars.get(charId);
				if (char == null || !char.existsAnim(animKey)) {
					Console.log('EventManager Play Anim: could not be reproduced "$animKey" in "$charId"', true);
					return;
				}
				char.playAnim(animKey, true);
			case 'Zoom Camera':
				var cam = PlayState.instance.cameraController;
				var zoom:Float = event.arguments.zoom ?? 1.0;
				if (event.arguments.mode != 'direct')
					zoom *= cam.stageZoom;
				var steps:Float = event.arguments.duration ?? 4.0;
				cam.zoomTo(zoom, steps * RhythmCore.stepInMs / 1000, easeByName(event.arguments.ease));
			case 'Change Note Skin':
				var charId:String = event.arguments.char;
				var skin:String = event.arguments.skin;
				if (!PlayState.instance.noteController.changeCharSkin(charId, skin))
					Console.log('EventManager Change Note Skin: char "$charId" or skin "$skin" not found', true);
			case 'Play Video':
				var name:String = event.arguments.video;
				if (name == null || name == '' || !videos.play(name, event.arguments.camera ?? 'other'))
					Console.log('EventManager Play Video: could not play "$name"', true);
			case 'Camera Bop':
				var cam = PlayState.instance.cameraController;
				cam.bopEvery = Std.int(event.arguments.rate ?? 4);
				cam.bopIntensity = event.arguments.intensity ?? 1.0;
			case 'Subtitle':
				var line:String = event.arguments.text ?? '';
				var secs:Float = event.arguments.seconds ?? 0.0;
				PlayState.instance.subtitleManager?.say(line, secs);
		}
		#if V_SLICE_SUPPORT
		modding.vslice.VSliceHooks.songEvent(event);
		#end
		#if HSCRIPT_ALLOWED
		var handler = eventScripts.get(event.name);
		if (handler != null)
			handler.call('onEvent', [event.arguments, event.time]);
		#end
	}

	public function applyEventsBefore(time:Float):Void {
		var allEvents = pendingEvents.copy();

		for (event in allEvents) {
			if (event.time >= time)
				break;

			switch (event.name) {
				case 'Change BPM':
					var newBPM:Float = event.arguments.bpm;
					if (!Math.isNaN(newBPM) && newBPM > 0) {
						PlayState.instance?.tracker?.onBpmChange();
						RhythmCore.changeBPM(newBPM);
					}
				case 'Change Scroll Speed':
					var newSpeed:Float = Std.parseFloat(Std.string(event.arguments.speed));
					if (!Math.isNaN(newSpeed))
						PlayState.instance.noteController.targetScrollSpeed = newSpeed;
				case 'Change Character':
					var char = cast PlayState.instance.chars.get(event.arguments.char);
					if (char != null && char.curCharacter != event.arguments.newCharacter) {
						char.changeCharacter(event.arguments.newCharacter);
						PlayState.instance.applyStageProps(char, event.arguments.char);
						var hud = PlayState.instance.controllerHUD;
						var icon = char.isPlayer ? hud.iconP1 : hud.iconP2;
						icon?.updateIcon(char.isPlayer, char.characterData, event.arguments.newCharacter);
					}
				case 'Camera Follow', 'Center Camera', 'Zoom Camera':
					var args:Dynamic = Reflect.copy(event.arguments);
					args.ease = 'INSTANT';
					args.duration = 0;
					handleEvent({name: event.name, arguments: args, time: event.time});
				case 'Camera Bop':
					handleEvent(event);
			}

			#if HSCRIPT_ALLOWED
			var handler = eventScripts.get(event.name);
			if (handler != null)
				handler.call('onEvent', [event.arguments, event.time]);
			#end

			pendingEvents.remove(event);
		}
	}

	// time-0 camera events land before the countdown, otherwise the camera swings as the song starts -JloorDev
	public function applyStartCameraEvents(?overSteps:Float):Void {
		for (event in pendingEvents.copy()) {
			if (event.time > 0)
				break;
			if (event.name != 'Camera Follow' && event.name != 'Zoom Camera')
				continue;
			var args:Dynamic = Reflect.copy(event.arguments);
			if (overSteps != null) {
				args.ease = 'sineInOut';
				args.duration = overSteps;
			} else if (event.name == 'Camera Follow')
				args.ease = 'INSTANT';
			else
				args.duration = 0;
			pendingEvents.remove(event);
			handleEvent({name: event.name, arguments: args, time: event.time});
		}
	}

	public function updateEvents(songTime:Float) {
		while (pendingEvents.length > 0 && pendingEvents[0].time <= songTime) {
			var event = pendingEvents.shift();
			if (onEvent != null)
				onEvent(event);
		}
	}

	public function destroy() {
		videos.destroy();
		pendingEvents = null;
		onEvent = null;
		#if HSCRIPT_ALLOWED
		for (handler in eventScripts)
			handler.destroy();
		eventScripts = null;
		#end
	}
}
