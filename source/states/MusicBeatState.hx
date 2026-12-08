package states;

import core.schema.data.JsonWatcher;
import core.ui.InfoHelpDebug;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class MusicBeatState extends State {
	public static var nextStickerPack:String = null;
	public static var skipNextTransIn:Bool = false;
	public static var skipNextTransOut:Bool = false;

	public var rhythmTracker:core.rhythm.RhythmTracker;

	#if HSCRIPT_ALLOWED
	public var scriptClassName:String = null;

	var script:ScriptHandler;
	#end

	var infoHelp:InfoHelpDebug;

	override function create():Void {
		super.create();

		if (nextStickerPack != null) {
			funkinIE.transitions.StickerTransition.instance().leave();
			nextStickerPack = null;
		}

		#if HSCRIPT_ALLOWED
		if (script == null)
			initScript();
		#end

		if (rhythmTracker == null)
			rhythmTracker = new core.rhythm.RhythmTracker();

		if (core.ConfigMain.globalData != null && core.ConfigMain.globalData.developerMode && infoHelp == null) {
			infoHelp = new InfoHelpDebug(FlxG.width - 300, 0, 0);
			add(infoHelp);
		}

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
			openSubState(new funkinIE.transitions.Transition(true, 0.2));
		skipNextTransIn = false;
	}

	#if HSCRIPT_ALLOWED
	function initScript() {
		var theclass = Type.getClass(this);
		var className = Type.getClassName(theclass).split('.').pop();

		script = new ScriptHandler(this);
		script.load(Paths.getPath(className, 'states'));
		script.exposeStatics(theclass);
		script.executeAll();
	}
	#end

	override function update(elapsed:Float):Void {
		#if HSCRIPT_ALLOWED
		if (script != null && script.callCancellable("onUpdateCancel", [elapsed]))
			return;
		#end

		super.update(elapsed);

		if (core.ConfigMain.globalData != null && core.ConfigMain.globalData.developerMode) {
			if (FlxG.keys.justPressed.F4)
				infoHelp.openUI();
		}

		if (!(Std.isOfType(FlxG.state, funkinIE.game.PlayState)) && FlxG.sound.music != null && FlxG.sound.music.playing)
			core.rhythm.RhythmCore.songPosition = FlxG.sound.music.time;

		rhythmTracker.check(stepHit, beatHit);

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
		var isGlobalSkip = core.ConfigMain.globalData != null && core.ConfigMain.globalData.skipTrans == true;
		var skipOut = skipNextTransOut || isGlobalSkip;

		if (packName != null && packName.length > 0) {
			nextStickerPack = packName;
			funkinIE.transitions.StickerTransition.instance().show(packName, function() {
				FlxG.switchState(() -> built);
			});
			return;
		}

		if (skipOut) {
			skipNextTransOut = false;
			FlxG.switchState(() -> built);
			return;
		}

		if (FlxG.state != null) {
			FlxG.state.openSubState(new funkinIE.transitions.Transition(false, 0.2, function() {
				FlxG.switchState(() -> built);
			}));
		} else {
			FlxG.switchState(state);
		}
	}

	public function stepHit(step:Int) {
		#if HSCRIPT_ALLOWED
		if (script != null) {
			if (script.callCancellable("onStepHitCancel", [step]))
				return;
			script.call("onStepHit", [step]);
		}
		#end

		if (core.ConfigMain.globalData != null && core.ConfigMain.globalData.developerMode)
			infoHelp.text = 'Beats: ${Std.int(step / 4)} - Steps: $step';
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
		infoHelp = null;
		rhythmTracker.reset();
		super.destroy();
	}
}
