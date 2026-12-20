package funkinIE.game.controllers;

import funkinIE.game.objects.sprites.notes.Note;
import core.schema.data.game.objects.RatingData;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class RatingJudge {
	public var data(default, null):RatingData;
	public var worstWindow(default, null):Float = 166.0;

	var ratings:Array<RatingDataType> = [];
	var missHealth:Float = -0.04;
	var missScore:Int = -10;
	#if HSCRIPT_ALLOWED
	var script:ScriptHandler;
	#end

	public function new(#if HSCRIPT_ALLOWED script:ScriptHandler #end) {
		#if HSCRIPT_ALLOWED
		this.script = script;
		#end
	}

	public function load(comboSkin:String):Void {
		data = FormatJson.readJson(Paths.getPath('game/ui/popup/$comboSkin/$comboSkin', 'json'));
		if (data?.ratings == null) {
			Console.log('WARNING: $comboSkin.json not found or invalid', true);
			return;
		}
		ratings = [];
		var best = 0.0;
		for (r in data.ratings) {
			if (r.window != null) {
				ratings.push(r);
				if (r.window > best) best = r.window;
			} else if (r.miss == true) {
				missHealth = r.health;
				missScore = r.score;
			}
		}
		ratings.sort((a, b) -> Reflect.compare(a.window, b.window));
		worstWindow = best > 0 ? best : 166.0;
	}

	public function getRatingForDiff(diff:Float):Null<RatingDataType> {
		if (ratings.length == 0) return null;
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onRatingDiffCancel', [])) return null;
		#end
		var a = Math.abs(diff);
		for (r in ratings)
			if (a <= r.window) return r;
		return null;
	}

	public function getHealthDrain(note:Note):Float {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onHealthDrainCancel', [])) return 0.0;
		#end
		return missHealth;
	}

	public function getMissScore():Int {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onMissScoreCancel', [])) return 0;
		#end
		return missScore;
	}
}