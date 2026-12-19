package modding;

import core.schema.interfaces.HotReloading;

class HotReloadStates extends flixel.FlxBasic {
	public static var instance:HotReloadStates;

	public function new() {
		super();
		instance = this;
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		if (!core.ConfigMain.globalData.developerMode)
			return;
		if (!FlxG.keys.justPressed.F5)
			return;

		var state = FlxG.state;
		if (state is MusicBeatState) {
			reload(cast state);
			return;
		}
	}

	public function reload(state:MusicBeatState):Void {
		if ((state is HotReloading)) {
			(cast state : HotReloading).onHotReload();
			return;
		}

		if (state.subState != null)
			state.closeSubState();

		#if HSCRIPT_ALLOWED
		var name = state.scriptClassName;
		if (name != null) {
			MusicBeatState.skipNextTransIn = true;
			MusicBeatState.skipNextTransOut = true;
			FlxG.signals.preStateSwitch.addOnce(function() {
				// core.system.Memory.clearGlobalCache(true);
				@:privateAccess core.system.Memory.persistentPathCache.clear();
			});
			MusicBeatState.switchState(() -> modding.scripting.types.ScriptClass.load(name));
			return;
		}
		#end

		FlxG.signals.preStateSwitch.addOnce(function() {
			@:privateAccess core.system.Memory.persistentPathCache.clear();
		});
		MusicBeatState.resetState();
	}
}
