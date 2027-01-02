package funkinIE.game.objects;

import flixel.math.FlxMath;
import flixel.util.FlxColor;
import flixel.group.FlxSpriteContainer;
import funkinIE.game.PlayState;
import funkinIE.game.objects.sprites.hud.*;
import funkinIE.game.controllers.CharacterController;
import core.graphics.sprites.FunkinSprite;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class Hud extends FlxSpriteContainer {
	static inline final BAR_Y_NORMAL:Float = 0.88;
	static inline final BAR_Y_DOWNSCROLL:Float = 0.10;
	static inline final DEFAULT_DAD_COLOR:FlxColor = 0xFFFF0000;
	static inline final DEFAULT_BF_COLOR:FlxColor = 0xFF66FF33;

	#if HSCRIPT_ALLOWED
	var scriptHUD:Null<ScriptHandler>;
	#end

	public var healthBarY:Float = 0;
	public var iconP1:Null<Icon>;
	public var iconP2:Null<Icon>;

	public var icons:Null<FlxSpriteContainer>;

	public var healthBarBG:Null<FunkinSprite>;
	public var healthBar:Null<Bar>;
	public var scoreText:Null<Scoring>;
	public var combo:Null<PopUp>;

	public function new(?script:ScriptHandler) {
		super();
		#if HSCRIPT_ALLOWED
		scriptHUD = script;
		#end
		createHUD();
	}

	public function createHUD():Void {
		#if HSCRIPT_ALLOWED
		if (scriptHUD != null)
			scriptHUD.call("onCreateHUD", []);
		#end

		healthBarY = FlxG.height * (SaveData.data.downscroll ? BAR_Y_DOWNSCROLL : BAR_Y_NORMAL);

		healthBarBG = new FunkinSprite(0, healthBarY + 5, true);
		healthBarBG.loadGraphic(Paths.image('game/ui/healthBar'));
		healthBarBG.scrollFactor.set();
		healthBarBG.x = (FlxG.width - healthBarBG.width) * 0.5;
		healthBarBG.antialiasing = SaveData.data.antialiasing;
		add(healthBarBG);

		var dadColor = DEFAULT_DAD_COLOR;
		var bfColor = DEFAULT_BF_COLOR;

		for (charData in PlayState.SONG.chars) {
			var char = cast(PlayState.instance?.chars.get(charData.id));
			if (char == null)
				continue;

			var isPlayer = CharacterController.namesPlayer.contains(charData.role);
			var isOpponent = CharacterController.namesOpponent.contains(charData.role);
			if (!isPlayer && !isOpponent)
				continue;

			var colorStr = char.characterData.icon.healthBarColor;
			if (colorStr != null) {
				var parsed = FlxColor.fromString(colorStr);
				if (isPlayer)
					bfColor = parsed;
				else
					dadColor = parsed;
			}

			var icon = new Icon(isPlayer, char.characterData, char.curCharacter);
			icon.scrollFactor.set();

			if (isPlayer)
				iconP1 = icon;
			else
				iconP2 = icon;
		}

		healthBar = new Bar(healthBarBG.x + 4, healthBarBG.y + 4, PlayState.instance.config.health, 'LEFT_TO_RIGHT', 2);
		healthBar.scrollFactor.set();
		healthBar.createFilledBar([dadColor, bfColor]);
		healthBar.antialiasing = SaveData.data.antialiasing;
		add(healthBar);

		scoreText = new Scoring(0, healthBarY + 40, scriptHUD);

		icons = new FlxSpriteContainer();
		if (iconP2 != null)
			icons.add(iconP2);
		if (iconP1 != null)
			icons.add(iconP1);
		add(icons);

		add(scoreText);

		updateIconPositions(0.016, true);

		combo = new PopUp(SaveData.data.comboPosX, SaveData.data.comboPosY, scriptHUD);
		add(combo);

		#if HSCRIPT_ALLOWED
		if (scriptHUD != null)
			scriptHUD.call("postCreateHUD", []);
		#end
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);

		var config = PlayState.instance?.config;
		if (config == null)
			return;

		var health = config.health;
		if (healthBar != null)
			healthBar.argument = health;

		if (iconP1 == null && iconP2 == null)
			return;

		var skipAnimHook = false;
		#if HSCRIPT_ALLOWED
		skipAnimHook = scriptHUD != null && scriptHUD.hasScripts && scriptHUD.callCancellable('onIconAnim', []);
		#end

		if (!skipAnimHook) {
			if (iconP1 != null)
				iconP1.updateState(elapsed, health);
			if (iconP2 != null)
				iconP2.updateState(elapsed, health);
			#if HSCRIPT_ALLOWED
			if (scriptHUD != null)
				scriptHUD.call("postIconAnim", []);
			#end
		}

		updateIconPositions(elapsed);
	}

	function updateIconPositions(elapsed:Float = 0.016, instant:Bool = false):Void {
		#if HSCRIPT_ALLOWED
		if (scriptHUD != null && scriptHUD.hasScripts && scriptHUD.callCancellable('onUpdateIconPositions', [elapsed]))
			return;
		#end

		if (healthBarBG == null)
			return;

		var health = PlayState.instance.config.health;
		var ratio = 1.0 - FlxMath.bound(health / 2.0, 0.0, 1.0);
		var centerX = healthBarBG.x + healthBarBG.width * ratio;
		var lerpVal = instant ? 1.0 : FlxMath.bound(elapsed * 12, 0.0, 1.0);

		if (iconP1 != null)
			iconP1.followHealthBar(centerX, healthBarBG.y, lerpVal, instant);
		if (iconP2 != null)
			iconP2.followHealthBar(centerX, healthBarBG.y, lerpVal, instant);
	}

	public function beatHit(beat:Float):Void {
		var gf = PlayState.instance?.chars?.gf;
		var danceEvery = gf != null ? gf.danceEvery : null;

		if (iconP1 != null)
			iconP1.onBeatHit(beat, danceEvery);
		if (iconP2 != null)
			iconP2.onBeatHit(beat, danceEvery);
	}

	public function applyDownscroll(newDownscroll:Bool):Void {
		healthBarY = FlxG.height * (newDownscroll ? BAR_Y_DOWNSCROLL : BAR_Y_NORMAL);

		if (scoreText != null)
			scoreText.y = healthBarY + 30;
		if (healthBarBG != null)
			healthBarBG.y = healthBarY;
		if (healthBar != null)
			healthBar.y = healthBarY + 4;

		#if HSCRIPT_ALLOWED
		if (scriptHUD != null)
			scriptHUD.call("postApplyDownscrollHUD", [newDownscroll]);
		#end
	}

	override function destroy():Void {
		super.destroy();
		combo = null;
		scoreText = null;
		iconP1 = null;
		iconP2 = null;
		healthBarBG = null;
		healthBar = null;
		scriptHUD = null;
	}
}
