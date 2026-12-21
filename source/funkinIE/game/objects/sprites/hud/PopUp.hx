package funkinIE.game.objects.sprites.hud;

import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import core.graphics.sprites.FunkinSprite;
import flixel.group.FlxSpriteContainer;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

@:nullSafety
class PopUp extends FlxTypedSpriteContainer<FunkinSprite> {
	#if HSCRIPT_ALLOWED
	var scriptPop:ScriptHandler;
	#end

	var comboPool:Array<FunkinSprite> = [];
	var numberPool:Array<FunkinSprite> = [];
	var missPool:Array<FunkinSprite> = [];
	var poolPaths:Map<FunkinSprite, String> = [];

	public var offsets:Array<Float> = [0, 0];

	public var onNoteHitPlayer:Void->Void = () -> {};
	public var onNoteHitMiss:Void->Void = () -> {};

	public function new(x:Float = 0, y:Float = 0, script:ScriptHandler) {
		super(x, y);
		scrollFactor.set(0, 0);
		#if HSCRIPT_ALLOWED
		scriptPop = script;
		#end
		onNoteHitPlayer = () -> onComboPopUp(PlayState.instance.playStateConfig.rating, funkinIE.game.PlayStateConfig.combo);
		onNoteHitMiss = onMissPopup;
	}

	public function onComboPopUp(comboName:String, combo:Int) {
		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop?.callCancellable('onComboPopUp', [comboName, combo]))
			return;
		#end

		killPoolInstant(comboPool);
		killPoolInstant(numberPool);

		var comboSprite = getFromPool(comboPool);

		var defaultPath = Paths.image('game/ui/popup/${funkinIE.game.PlayStateConfig.comboSkin}/$comboName');
		var skinData = getSkinData('rating', comboName);

		final comboPath:String = (skinData != null && skinData.path != null) ? skinData.path : (defaultPath ?? "");
		setupSprite(comboSprite, comboPath, skinData != null && skinData.scale != null ? skinData.scale : 0.62,
			this.x + (skinData != null && skinData.offsetX != null ? skinData.offsetX : -160),
			this.y + (skinData != null && skinData.offsetY != null ? skinData.offsetY : -90));

		playStandardPopupTween(comboSprite);

		if (combo >= 10)
			onShowComboNumbers(combo);
	}

	function onShowComboNumbers(combo:Int) {
		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop.callCancellable('onShowComboNumbers', [combo]))
			return;
		#end

		var comboStr = StringTools.lpad(Std.string(combo), "0", 3);
		var separatedScore = [];

		for (i in 0...comboStr.length)
			separatedScore.push(Std.parseInt(comboStr.charAt(i)));

		var daLoop = 0;
		for (i in separatedScore) {
			var numScore = getFromPool(numberPool);
			var digitStr = Std.string(i);

			var defaultPath = Paths.image('game/ui/popup/${funkinIE.game.PlayStateConfig.comboSkin}/nums/digit-$i');
			var skinDigit = getSkinData('number', digitStr);

			var spacing = skinDigit != null && skinDigit.spacing != null ? skinDigit.spacing : 32;
			final digitPath:String = (skinDigit != null && skinDigit.path != null) ? skinDigit.path : (defaultPath ?? "");

			setupSprite(numScore, digitPath, skinDigit != null && skinDigit.scale != null ? skinDigit.scale : 0.38,
				this.x
				+ (spacing * daLoop)
				+ (skinDigit != null && skinDigit.offsetX != null ? skinDigit.offsetX : -150)
				+ offsets[0],
				this.y
				+ (skinDigit != null && skinDigit.offsetY != null ? skinDigit.offsetY : 0)
				+ offsets[1]);

			playStandardPopupTween(numScore, false);
			daLoop++;
		}
	}

	public function onMissPopup() {
		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop.callCancellable('onMissPopup', []))
			return;
		#end

		killPoolInstant(missPool);

		var rating = getFromPool(missPool);
		var defaultPath = Paths.image('game/ui/popup/${funkinIE.game.PlayStateConfig.comboSkin}/miss');
		var skinData = getSkinData('miss', 'miss');

		final comboPath:String = (skinData != null && skinData.path != null) ? skinData.path : (defaultPath ?? "");
		setupSprite(rating, comboPath, skinData != null && skinData.scale != null ? skinData.scale : 0.62,
			this.x + (skinData != null && skinData.offsetX != null ? skinData.offsetX : -145),
			this.y + (skinData != null && skinData.offsetY != null ? skinData.offsetY : -90));

		playStandardPopupTween(rating);
	}

	/**
	 * Configure the visibility, graphic, scale, and position of a sprite in a clean way.
	 */
	function setupSprite(sprite:FunkinSprite, assetPath:String, scaleMultiplier:Float, posX:Float, posY:Float) {
		sprite.alpha = 1;
		sprite.visible = true;

		if (poolPaths.get(sprite) != assetPath) {
			sprite.loadGraphic(assetPath);
			poolPaths.set(sprite, assetPath);
		}

		sprite.x = posX;
		sprite.y = posY;

		sprite.scale.set(1, 1);
		sprite.updateHitbox();
		sprite.setGraphicSize(Std.int(sprite.width * scaleMultiplier));
		sprite.updateHitbox();
	}

	/*
	 * Effect Bump
	 */
	function playStandardPopupTween(sprite:FunkinSprite, ?isRating:Bool = true) {
		FlxTween.cancelTweensOf(sprite);

		if (isRating == null)
			isRating = true;

		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop?.call('onPopUpAnimCancel', [sprite, isRating]))
			return;
		#end

		sprite.alpha = 1;
		sprite.velocity.set(0, 0);

		if (isRating) {
			sprite.acceleration.y = 550;
			sprite.velocity.y = -FlxG.random.int(140, 175);
			sprite.velocity.x = -FlxG.random.int(0, 10);
		} else {
			sprite.acceleration.y = FlxG.random.int(200, 300);
			sprite.velocity.y = -FlxG.random.int(140, 160);
			sprite.velocity.x = FlxG.random.float(-5, 5);
		}

		var delay = RhythmCore.crochet * (isRating ? 0.001 : 0.002);

		FlxTween.tween(sprite, {alpha: 0}, 0.2, {
			onComplete: function(tween:FlxTween) {
				sprite.kill();
			},
			startDelay: delay,
			ease: core.util.EaseUtil.stepped(2)
		});
	}

	public function getSkinData(type:String, details:String):Dynamic {
		#if HSCRIPT_ALLOWED
		if (scriptPop.hasScripts) {
			var result = scriptPop.call('onSkinCombo', [type, details]);
			if (result != null && result != false)
				return result;
		}
		#end
		return funkinIE.game.PlayState.instance?.noteController?.popupImage(type, details);
	}

	public function killPoolInstant(pool:Array<FunkinSprite>) {
		for (sprite in pool) {
			if (sprite.exists && sprite.alive) {
				FlxTween.cancelTweensOf(sprite);
				FlxTween.cancelTweensOf(sprite.scale);
				sprite.alpha = 0;
				sprite.kill();
			}
		}
	}

	function getFromPool(pool:Array<FunkinSprite>) {
		for (sprite in pool) {
			if (!sprite.exists) {
				sprite.revive();
				return sprite;
			}
		}
		var newSprite = new FunkinSprite(0, 0, true);
		pool.push(newSprite);
		add(newSprite);
		return newSprite;
	}

	override public function destroy() {
		comboPool = [];
		numberPool = [];
		missPool = [];
		poolPaths.clear();

		super.destroy();
	}
}
