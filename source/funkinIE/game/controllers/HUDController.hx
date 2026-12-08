package funkinIE.game.controllers;

import funkinIE.game.PlayState;
import funkinIE.game.objects.Bar;
import funkinIE.game.objects.PopUp;
import flixel.text.FlxText;
import core.graphics.sprites.FunkinSprite;
import funkinIE.game.objects.sprites.Icon;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class HUDController extends flixel.group.FlxSpriteContainer {
	#if HSCRIPT_ALLOWED
	var scriptHUD:ScriptHandler;
	#end

	static inline var barYNORMAL:Float = 0.88;
	static inline var barYDOWNSCROLL:Float = 0.10;

	public var iconP1:Icon;
	public var iconP2:Icon;
	public var healthBarBG:FunkinSprite;
	public var healthBar:Bar;
	public var healthBarY:Float = 0;
	public var scoreText:FlxText;
	public var combo:PopUp;

	public var intendedScore:Float = 0;
	public var lerpDuration:Float = 1;
	public var lerpTimer:Float = 0;
	public var lerpScore:Bool = false;

	public function new(script:ScriptHandler) {
		super();
		#if HSCRIPT_ALLOWED
		scriptHUD = script;
		#end
		createHUD();
	}

	public function createHUD() {
		#if HSCRIPT_ALLOWED
		scriptHUD.call("onCreateHUD", []);
		#end
		healthBarY = FlxG.height * (SaveData.data.downscroll ? barYDOWNSCROLL : barYNORMAL);

		healthBarBG = new FunkinSprite(0, healthBarY + 5, true);
		healthBarBG.loadGraphic(Paths.getPath('game/ui/healthBar', 'image'));
		healthBarBG.scrollFactor.set(0, 0);
		healthBarBG.x = (FlxG.width - healthBarBG.width) * 0.5;
		healthBarBG.antialiasing = SaveData.data.antialiasing;
		add(healthBarBG);

		healthBar = new Bar(healthBarBG.x + 4, healthBarBG.y + 4, PlayState.instance.playStateConfig.health, 'LEFT_TO_RIGHT', 2);
		healthBar.scrollFactor.set(0, 0);

		var dadColor = 0xFFFF0000;
		var bfColor = 0xFF66FF33;
		for (charData in PlayState.SONG.chars) {
			var char = cast(PlayState.instance.chars.get(charData.id));
			if (char == null)
				continue;
			var isPlayer = funkinIE.game.controllers.CharacterController.namesPlayer.contains(charData.role);
			var isOpponent = funkinIE.game.controllers.CharacterController.namesOpponent.contains(charData.role);
			if (isPlayer && char.characterData.icon.healthBarColor != null)
				bfColor = flixel.util.FlxColor.fromString(char.characterData.icon.healthBarColor);
			if (isOpponent && char.characterData.icon.healthBarColor != null)
				dadColor = flixel.util.FlxColor.fromString(char.characterData.icon.healthBarColor);
		}
		healthBar.createFilledBar([dadColor, bfColor]);
		add(healthBar);

		scoreText = new FlxText(0, healthBarY + 30, FlxG.width, "Score: 0 // Combo Breaks: 0");
		scoreText.setFormat(Paths.getPath('Funkin.otf', 'font'), 20, 0xFFFFFFFF, "center");
		scoreText.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
		scoreText.antialiasing = SaveData.data.antialiasing;
		scoreText.scrollFactor.set(0, 0);
		add(scoreText);

		for (charData in PlayState.SONG.chars) {
			var char = cast(PlayState.instance.chars.get(charData.id));
			if (char == null)
				continue;
			var isPlayer = funkinIE.game.controllers.CharacterController.namesPlayer.contains(charData.role);
			var isOpponent = funkinIE.game.controllers.CharacterController.namesOpponent.contains(charData.role);
			if (!isPlayer && !isOpponent)
				continue;
			var icon = new funkinIE.game.objects.sprites.Icon(isPlayer, char.characterData, char.curCharacter);
			icon.scrollFactor.set(0, 0);
			add(icon);

			if (isPlayer)
				iconP1 = icon;
			else
				iconP2 = icon;
		}
		updateIconPositions(0.016, true);

		combo = new PopUp(SaveData.data.comboPosX, SaveData.data.comboPosY, scriptHUD);
		add(combo);

		#if HSCRIPT_ALLOWED
		scriptHUD.call("postCreateHUD", []);
		#end
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		updateScore(elapsed);

		if (PlayState.instance == null || PlayState.instance.playStateConfig == null)
			return;

		if (healthBar != null)
			healthBar.argument = PlayState.instance.playStateConfig.health;

		if (iconP1 == null && iconP2 == null)
			return;

		for (icon in [iconP1, iconP2]) {
			if (icon != null && icon.scale.x > icon.baseScale) {
				icon.scale.x = flixel.math.FlxMath.lerp(icon.scale.x, icon.baseScale, elapsed * 12);
				icon.scale.y = flixel.math.FlxMath.lerp(icon.scale.y, icon.baseScale, elapsed * 12);
			}
		}

		updateLosingAnim();
		updateIconPositions(elapsed);
	}

	function animScore(elapsed:Float) {
		#if HSCRIPT_ALLOWED
		if (scriptHUD.hasScripts && scriptHUD.callCancellable('onAnimScoreCancel', [elapsed]))
			return;
		#end
		if (lerpScore) {
			lerpTimer += elapsed;
			var timer = flixel.math.FlxMath.bound(lerpTimer / lerpDuration, 0, 1);
			intendedScore = flixel.math.FlxMath.lerp(intendedScore, funkinIE.game.PlayStateConfig.score, timer);
			if (timer >= 1 || Math.abs(intendedScore - funkinIE.game.PlayStateConfig.score) < 1) {
				intendedScore = funkinIE.game.PlayStateConfig.score;
				lerpScore = false;
				lerpTimer = 0;
			}
		} else {
			intendedScore = funkinIE.game.PlayStateConfig.score;
			lerpTimer = 0;
		}
	}

	public var songScore(get, never):String;

	function get_songScore():String
		return InfiniteUtil.formatNumber(Math.round(intendedScore));

	function updateScore(elapsed:Float) {
		animScore(elapsed);

		#if HSCRIPT_ALLOWED
		if (scriptHUD.hasScripts && scriptHUD.callCancellable('onUpdateScore', [songScore, elapsed]))
			return;
		#end

		if (SaveData.data.botplay)
			scoreText.text = 'BOTPLAY';
		else
			scoreText.text = 'Score: $songScore // Combo Breaks: ${funkinIE.game.PlayStateConfig.misses}';
	}

	public function applyDownscroll(newDownscroll:Bool):Void {
		healthBarY = FlxG.height * (newDownscroll ? barYDOWNSCROLL : barYNORMAL);
		if (scoreText != null)
			scoreText.y = healthBarY + 30;
		if (healthBarBG != null)
			healthBarBG.y = healthBarY;
		if (healthBar != null)
			healthBar.y = healthBarY + 4;

		#if HSCRIPT_ALLOWED
		scriptHUD.call("postApplyDownscrollHUD", [newDownscroll]);
		#end
	}

	var p1Losing:Bool = false;
	var p2Losing:Bool = false;

	function updateLosingAnim():Null<Dynamic> {
		#if HSCRIPT_ALLOWED
		if (scriptHUD.hasScripts && scriptHUD.callCancellable('onIconAnim', []))
			return null;
		#end

		if (iconP1 != null) {
			var losing = PlayState.instance.playStateConfig.health < 0.4;
			if (losing != p1Losing) {
				p1Losing = losing;
				iconP1.playAnim(losing ? 'losing' : 'normal');
			}
		}

		if (iconP2 != null) {
			var losing = PlayState.instance.playStateConfig.health > 1.6;
			if (losing != p2Losing) {
				p2Losing = losing;
				iconP2.playAnim(losing ? 'losing' : 'normal');
			}
		}

		#if HSCRIPT_ALLOWED
		scriptHUD.call("postIconAnim", []);
		#end

		return null;
	}

	function updateIconPositions(elapsed:Float = 0.016, instant:Bool = false) {
		#if HSCRIPT_ALLOWED
		if (scriptHUD != null && scriptHUD.hasScripts && scriptHUD.callCancellable('onUpdateIconPositions', [elapsed]))
			return;
		#end

		if (healthBarBG == null)
			return;

		var ratio = 1.0 - Math.max(0, Math.min(PlayState.instance.playStateConfig.health / 2.0, 1.0));
		var centerX = healthBarBG.x + healthBarBG.width * ratio;
		var lerpVal = instant ? 1.0 : Math.max(0, Math.min(1, elapsed * 12));

		var icons = [iconP1, iconP2];
		var offsets = [55, -55];

		for (i in 0...icons.length) {
			var icon = icons[i];
			if (icon == null)
				continue;

			var targetX = centerX - icon.width * 0.5 + offsets[i];
			var targetY = healthBarBG.y - icon.height * 0.5;

			icon.x = instant ? targetX : flixel.math.FlxMath.lerp(icon.x, targetX, lerpVal);
			icon.y = targetY;
		}
	}

	public function beatHit(beat:Float) {
		if (iconP1 == null && iconP2 == null)
			return;
		var gf = PlayState.instance?.chars?.gf;
		for (icon in [iconP1, iconP2]) {
			if (icon == null || !icon.bumpInBeats)
				continue;
			// with a gf the icons bop with her dance -JloorDev
			var every = gf != null ? Math.max(1, gf.danceEvery) : icon.stepTempo;
			if (Math.floor(beat % every) == 0)
				icon.scale.set(1.2 * icon.baseScale, 1.2 * icon.baseScale);
		}
	}

	override function destroy() {
		super.destroy();
		combo = null;
		scoreText = null;
		iconP1 = null;
		iconP2 = null;
		healthBarBG = null;
		healthBar = null;
	}
}
