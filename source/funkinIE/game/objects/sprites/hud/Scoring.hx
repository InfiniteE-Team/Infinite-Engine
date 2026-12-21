package funkinIE.game.objects.sprites.hud;

import flixel.math.FlxMath;
import flixel.text.FlxText;
import funkinIE.game.PlayStateConfig;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

/**
 * HUD element that displays the player's score data (score, combo breaks, and botplay status) on screen.
 */
class Scoring extends FlxText {
	#if HSCRIPT_ALLOWED
	var scriptHUD:ScriptHandler;
	#end

	public var lerpStartScore:Float = 0;
	public var intendedScore:Float = 0;
	public var lerpDuration:Float = 1;
	public var lerpTimer:Float = 0;
	public var lerpScore:Bool = false;

	public function new(x:Float, y:Float #if HSCRIPT_ALLOWED, ?script:ScriptHandler #end) {
		super(x, y, FlxG.width, "Score: 0 // Combo Breaks: 0");
		#if HSCRIPT_ALLOWED
		scriptHUD = script;
		#end
		setFormat(Paths.font('Funkin.otf'), 20, 0xFFFFFFFF, "center");
		setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
		antialiasing = SaveData.data.antialiasing;
		scrollFactor.set(0, 0);
	}

	public var songScore(get, never):String;

	function get_songScore():String
		return InfiniteUtil.formatNumber(Math.round(intendedScore));

	override public function update(elapsed:Float) {
		super.update(elapsed);
		updateScore(elapsed);
	}

	function updateScore(elapsed:Float) {
		animScore(elapsed);

		#if HSCRIPT_ALLOWED
		if (scriptHUD.hasScripts && scriptHUD.callCancellable('onUpdateScore', [songScore, elapsed]))
			return;
		#end

		if (SaveData.data.botplay)
			text = 'BOTPLAY';
		else
			text = 'Score: $songScore // Combo Breaks: ${PlayStateConfig.misses}';
	}

	function animScore(elapsed:Float) {
		#if HSCRIPT_ALLOWED
		if (scriptHUD.hasScripts && scriptHUD.callCancellable('onAnimScoreCancel', [elapsed]))
			return;
		#end
		if (lerpScore) {
			lerpTimer += elapsed;
			var timer = FlxMath.bound(lerpTimer / lerpDuration, 0, 1);
			intendedScore = FlxMath.lerp(lerpStartScore, PlayStateConfig.score, timer);

			if (timer >= 1.0) {
				intendedScore = PlayStateConfig.score;
				lerpScore = false;
				lerpTimer = 0;
			}
		} else {
			intendedScore = PlayStateConfig.score;
			lerpTimer = 0;
		}
	}

	public function hitSustainNotes(hasSustain:Bool, sustainLength:Float = 0, scoreBeforeHit:Float = 0, rating) {
		if (hasSustain && sustainLength > 0) {
			lerpStartScore = lerpScore ? intendedScore : scoreBeforeHit;
			intendedScore = lerpStartScore;
			lerpScore = true;
			lerpDuration = Math.max(sustainLength / 1000.0, 0.01);
			lerpTimer = 0;
		} else if (rating != null)
			lerpStartScore += rating.score;
	}
}
