package states;

import core.schema.data.JsonWatcher;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end
import core.rhythm.RhythmTracker;
import funkinIE.transitions.Transition;
import core.ui.InfoHelpDebug;

class MusicBeatState extends State {
	public static var nextStickerPack:String = null;
	public static var skipNextTransIn:Bool = false;
	public static var skipNextTransOut:Bool = false;

	public var tracker:RhythmTracker;

	#if HSCRIPT_ALLOWED
	public var scriptClassName:String = null;

	var script:ScriptHandler;
	#end

	override function create():Void {
		super.create();

		#if HSCRIPT_ALLOWED
		if (script == null)
			initScript();
		#end

		if (tracker == null)
			tracker = new RhythmTracker();

		var isGlobalSkip = core.ConfigMain.globalData != null && core.ConfigMain.globalData.skipTrans == true;
		var skipIn = skipNextTransIn || isGlobalSkip;

		#if HSCRIPT_ALLOWED
		script.call("onCreate", []);
		#end

		if (skipIn) {
			skipNextTransIn = false;
			return;
		}
		if (!skipNextTransIn && !isGlobalSkip)
			openSubState(new Transition(true, 0.2));
		skipNextTransIn = false;
	}

	#if HSCRIPT_ALLOWED
	function initScript() {
		var className = Type.getClassName(Type.getClass(this)).split('.').pop();
		script = new ScriptHandler(this);
		script.load(Paths.stateScript(className));
		script.executeAll();
	}
	#end

	override function update(elapsed:Float):Void {
		#if HSCRIPT_ALLOWED
		if (script != null && script.callCancellable("onUpdateCancel", [elapsed]))
			return;
		#end

		super.update(elapsed);

		if (!Std.isOfType(FlxG.state, funkinIE.game.PlayState) && FlxG.sound.music != null && FlxG.sound.music.playing)
			RhythmCore.songPosition = FlxG.sound.music.time;

		tracker.check(stepHit, beatHit);

		if (InfoHelpDebug.instance != null)
			InfoHelpDebug.instance.tracker = tracker;

		#if HSCRIPT_ALLOWED
		if (script != null)
			script.call("onUpdate", [elapsed]);
		#end
	}

	public static function resetState():Void {
		if (core.ConfigMain.globalData != null && core.ConfigMain.globalData.developerMode)
			JsonWatcher.updateSwitch();
		FlxG.resetState();
	}

	public static function switchState(state:() -> MusicBeatState, ?packName:String = null):Void {
		if (core.ConfigMain.globalData != null && core.ConfigMain.globalData.developerMode)
			JsonWatcher.updateSwitch();

		var built = state();
		var next = reusable(built, state);
		var isGlobalSkip = core.ConfigMain.globalData != null && core.ConfigMain.globalData.skipTrans == true;
		var skipOut = skipNextTransOut || isGlobalSkip;

		if (packName != null && packName.length > 0) {
			nextStickerPack = packName;
			funkinIE.transitions.StickerTransition.instance().show(packName, function() {
				FlxG.switchState(next);
			});
			return;
		}

		if (skipOut) {
			skipNextTransOut = false;
			FlxG.switchState(next);
			return;
		}

		if (FlxG.state != null)
			FlxG.state.openSubState(new Transition(false, 0.2, function() FlxG.switchState(next)));
		else
			FlxG.switchState(next);
	}

	static function reusable(built:MusicBeatState, factory:() -> MusicBeatState):() -> MusicBeatState {
		var pending:MusicBeatState = built;
		return () -> {
			var next:MusicBeatState = pending ?? factory();
			pending = null;
			return next;
		};
	}

	public function stepHit(step:Int) {
		#if HSCRIPT_ALLOWED
		if (script != null) {
			if (script.callCancellable("onStepHitCancel", [step]))
				return;
			script.call("onStepHit", [step]);
		}
		#end
	}

	public function beatHit(beat:Float):Void {
		#if HSCRIPT_ALLOWED
		if (script != null) {
			if (script.callCancellable("onBeatHitCancel", [beat]))
				return;
			script.call("onBeatHit", [beat]);
		}
		#end
	}

	override function destroy():Void {
		JsonWatcher.clear();
		#if HSCRIPT_ALLOWED
		if (script != null) {
			script.call("onDestroy", []);
			script.destroy();
			script = null;
		}
		#end
		tracker.reset();
		super.destroy();
	}
}
