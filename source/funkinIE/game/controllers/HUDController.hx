package funkinIE.game.controllers;

import flixel.math.FlxMath;
import funkinIE.game.PlayState;
import funkinIE.game.objects.Bar;
import funkinIE.game.objects.PopUp;
import core.graphics.sprites.FunkinSprite;
import funkinIE.game.objects.sprites.Icon;
import funkinIE.game.objects.Scoring;
import funkinIE.game.controllers.CharacterController;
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
	public var scoreText:Scoring;
	public var combo:PopUp;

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
			var isPlayer = CharacterController.namesPlayer.contains(charData.role);
			var isOpponent = CharacterController.namesOpponent.contains(charData.role);
			if (isPlayer && char.characterData.icon.healthBarColor != null)
				bfColor = flixel.util.FlxColor.fromString(char.characterData.icon.healthBarColor);
			if (isOpponent && char.characterData.icon.healthBarColor != null)
				dadColor = flixel.util.FlxColor.fromString(char.characterData.icon.healthBarColor);
		}
		healthBar.createFilledBar([dadColor, bfColor]);
		add(healthBar);

		scoreText = new Scoring(0, healthBarY + 40, scriptHUD);

		for (charData in PlayState.SONG.chars) {
			var char = cast(PlayState.instance.chars.get(charData.id));
			if (char == null)
				continue;
			var isPlayer = CharacterController.namesPlayer.contains(charData.role);
			var isOpponent = CharacterController.namesOpponent.contains(charData.role);
			if (!isPlayer && !isOpponent)
				continue;
			var icon = new Icon(isPlayer, char.characterData, char.curCharacter);
			icon.scrollFactor.set(0, 0);
			add(icon);

			if (isPlayer)
				iconP1 = icon;
			else
				iconP2 = icon;
		}
		add(scoreText);

		updateIconPositions(0.016, true);

		combo = new PopUp(SaveData.data.comboPosX, SaveData.data.comboPosY, scriptHUD);
		add(combo);

		#if HSCRIPT_ALLOWED
		scriptHUD.call("postCreateHUD", []);
		#end
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		if (PlayState.instance == null || PlayState.instance.playStateConfig == null)
			return;

		var health = PlayState.instance.playStateConfig.health;
		if (healthBar != null)
			healthBar.argument = health;

		if (iconP1 == null && iconP2 == null)
			return;

		var skipAnimHook = false;
		#if HSCRIPT_ALLOWED
		skipAnimHook = scriptHUD.hasScripts && scriptHUD.callCancellable('onIconAnim', []);
		#end

		for (icon in [iconP1, iconP2]) {
			if (icon == null)
				continue;
			if (!skipAnimHook)
				icon.updateState(elapsed, health);
		}

		#if HSCRIPT_ALLOWED
		if (!skipAnimHook)
			scriptHUD.call('postIconAnim', []);
		#end

		updateIconPositions(elapsed);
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
		var lerpVal = instant ? 1.0 : FlxMath.bound(elapsed * 12, 0, 1);

		for (icon in [iconP1, iconP2]) {
			if (icon != null)
				icon.followHealthBar(centerX, healthBarBG.y, lerpVal, instant);
		}
	}

	public function beatHit(beat:Float) {
		if (iconP1 == null && iconP2 == null)
			return;
		var gf = PlayState.instance?.chars?.gf;
		var danceEvery = gf != null ? gf.danceEvery : null;
		for (icon in [iconP1, iconP2]) {
			if (icon != null)
				icon.onBeatHit(beat, danceEvery);
		}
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
