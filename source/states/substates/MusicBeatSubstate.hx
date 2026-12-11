package states.substates;

import core.schema.data.JsonWatcher;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end
import funkinIE.game.controllers.InputController;
import core.rhythm.RhythmTracker;
import core.ui.InfoHelpDebug;

class MusicBeatSubstate extends Substate {
	var tracker:RhythmTracker;

	#if HSCRIPT_ALLOWED
	var script:ScriptHandler;
	#end

	override function create():Void {
		#if HSCRIPT_ALLOWED
		if (script == null)
			initScript();
		#end
		super.create();

		tracker = new RhythmTracker();

		#if HSCRIPT_ALLOWED
		script.call("onCreate", []);
		#end
	}

	#if HSCRIPT_ALLOWED
	function initScript() {
		var className = Type.getClassName(Type.getClass(this)).split('.').pop();
		script = new ScriptHandler(this);
		script.load(Paths.getPath(className, 'substates'));
		script.executeAll();
	}
	#end

	override function update(elapsed:Float):Void {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onUpdateCancel", [elapsed]))
			return;
		#end

		super.update(elapsed);

		tracker.check(stepHit, beatHit);

		if (InfoHelpDebug.instance != null)
			InfoHelpDebug.instance.tracker = tracker;

		#if HSCRIPT_ALLOWED
		script.call("onUpdate", [elapsed]);
		#end
	}

	public function stepHit(step:Int):Void {
		#if HSCRIPT_ALLOWED
		script.call("onStepHit", [step]);
		#end
	}

	public function beatHit(beat:Float):Void {
		#if HSCRIPT_ALLOWED
		script.call("onBeatHit", [beat]);
		#end
	}

	override function destroy():Void {
		JsonWatcher.clear();
		#if HSCRIPT_ALLOWED
		script.call("onDestroy", []);
		script.destroy();
		script = null;
		#end

		tracker.reset();

		super.destroy();
	}
}
