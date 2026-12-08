package modding.vslice;

// V-Slice sends every script event to the stage, the characters and the song; this does the same for the scripted ones -JloorDev
class VSliceHooks {
	static var receivers:Array<Dynamic> = [];
	static var broken:haxe.ds.ObjectMap<Dynamic, Array<String>> = new haxe.ds.ObjectMap();

	static final PER_FRAME = ['update', 'onUpdate', 'onStepHit', 'onBeatHit', 'onAnimationFrame'];

	public static var failures:Int = 0;
	public static var modEvents:Map<String, funkin.play.event.SongEvent> = new Map();

	public static function reset():Void {
		receivers = [];
		broken = new haxe.ds.ObjectMap();
		failures = 0;
		modEvents = new Map();
		funkin.play.GameOverSubState.reset();
		funkin.play.character.BaseCharacter.clearWrappers();
		funkin.Conductor.stepHit.removeAll();
		funkin.Conductor.beatHit.removeAll();
	}

	public static function register(receiver:Dynamic):Void {
		if (receiver != null && !receivers.contains(receiver))
			receivers.push(receiver);
	}

	public static function unregister(receiver:Dynamic):Void
		receivers.remove(receiver);

	public static var active(get, never):Bool;

	static function get_active():Bool
		return receivers.length > 0;

	public static function dispatch(hook:String, event:Dynamic):Void {
		if (receivers.length == 0)
			return;
		for (r in receivers.copy())
			call(r, hook, event);
	}

	public static function call(receiver:Dynamic, hook:String, event:Dynamic):Void {
		if (broken.get(receiver)?.contains(hook) == true)
			return;
		if (Std.isOfType(receiver, funkin.modding.module.Module)) {
			var module:funkin.modding.module.Module = cast receiver;
			if (!module.active || !module.runsInGameplay())
				return;
		}
		var fn = Reflect.field(receiver, hook);
		if (fn == null || !Reflect.isFunction(fn))
			return;
		var ps = funkin.play.PlayState.instance;
		var hud = ps?.camHUD;
		var hudVisible = hud?.visible ?? true;
		var hudAlpha = hud?.alpha ?? 1.0;
		var inCutscene = ps?.isInCutscene ?? false;
		try {
			Reflect.callMethod(receiver, fn, [event]);
		} catch (err:Dynamic) {
			failures++;
			if (!PER_FRAME.contains(hook) && hook != 'onDestroy' && ps != null) {
				try {
					if (hud != null && hud.exists) {
						hud.visible = hudVisible;
						hud.alpha = hudAlpha;
					}
					ps.isInCutscene = inCutscene;
					if (event != null && Reflect.hasField(event, 'eventCanceled'))
						event.eventCanceled = false;
				} catch (_:Dynamic) {}
			}
			if (PER_FRAME.contains(hook)) {
				if (!broken.exists(receiver))
					broken.set(receiver, []);
				broken.get(receiver).push(hook);
				Console.log('[V-Slice] ${nameOf(receiver)}.$hook failed, skipping it from now on: $err', true);
			} else
				Console.log('[V-Slice] ${nameOf(receiver)}.$hook failed: $err', true);
		}
	}

	static function nameOf(receiver:Dynamic):String {
		var id:String = Reflect.getProperty(receiver,
			'stageId') ?? Reflect.getProperty(receiver, 'characterId') ?? Reflect.getProperty(receiver, 'moduleId') ?? Reflect.getProperty(receiver, 'id');
		return id ?? Type.getClassName(Type.getClass(receiver));
	}

	public static function event(type:String, ?fields:Dynamic):Dynamic {
		var e:Dynamic = fields ?? {};
		e.type = type;
		e.eventCanceled = false;
		e.cancelable = false;
		e.cancel = () -> e.eventCanceled = true;
		e.cancelEvent = () -> e.eventCanceled = true;
		e.stopPropagation = () -> {};
		return e;
	}

	public static function songEvent(e:core.schema.data.song.SongData.EventsData):Void {
		var args:Dynamic = e.arguments;
		var kind:String = args?.vsKind ?? e.name;
		var value:Dynamic = args?.vsValue ?? args;
		var own = modEvents.get(kind);
		if (own != null)
			call(own, 'handleEvent', new funkin.data.song.SongEventData(e.time, kind, value));
		if (receivers.length == 0)
			return;
		dispatch('onSongEvent', event('SONG_EVENT', {eventData: {eventKind: kind, value: value, time: e.time}}));
	}

	public static function noteEvent(type:String, note:funkinIE.game.objects.sprites.notes.Note, ?judgement:String):Dynamic {
		var dir = note?.direction ?? 0;
		var data:Dynamic = {
			time: note?.strumTime ?? 0.0,
			data: dir,
			length: 0.0,
			kind: note?.noteType,
			getDirection: () -> dir % 4,
			getMustHitNote: () -> note?.mustPress == true
		};
		return event(type, {
			// the engine already scored it, scripts that redo the hit must not score it again -JloorDev
			note: {
				kind: note?.noteType,
				noteData: data,
				direction: dir % 4,
				mustPress: note?.mustPress == true,
				scoreable: false,
				isHoldNote: false,
				holdNoteSprite: null
			},
			doesNotesplash: false,
			judgement: judgement,
			isComboBreak: false,
			healthChange: 0.0,
			score: 0
		});
	}
}
