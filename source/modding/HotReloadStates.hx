package modding;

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
		if (state is MusicBeatState)
			reload(cast state);
	}

	public function reload(state:MusicBeatState):Void {
		if ((state is states.HotReloading)) {
			(cast state : states.HotReloading).onHotReload();
			return;
		}
		#if HSCRIPT_ALLOWED
		@:privateAccess {
			if (state.script != null)
				state.script.hotReload();
			Paths.persistentPathCache.clear();
		}
		var name = state.scriptClassName;
		if (name != null) {
			MusicBeatState.skipNextTransIn = true;
			MusicBeatState.skipNextTransOut = true;
			MusicBeatState.switchState(() -> modding.scripting.types.ScriptClass.load(name));
			return;
		}
		#end
		@:privateAccess Paths.persistentPathCache.clear();
		MusicBeatState.resetState();
	}
}
