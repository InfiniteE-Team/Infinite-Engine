package funkinIE.game.objects.sprites.hud;

import flixel.tweens.FlxTween;
import core.graphics.sprites.FunkinSprite;
import core.schema.data.extensions.SpriteData.ObjectData;
import core.schema.data.extensions.TweenData;
import core.schema.data.game.RatingData;
import funkinIE.game.controllers.RatingJudge;
import funkinIE.game.PlayState;
import funkinIE.game.PlayStateConfig;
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

	public var offsets:Array<Float> = [0, 0];

	var judge(get, never):Null<RatingJudge>;

	inline function get_judge():Null<RatingJudge>
		return PlayState.instance?.noteController?.judge;

	public var onPlayerHit:Void->Void = () -> {};
	public var onNoteHitMiss:Void->Void = () -> {};

	public function new(x:Float = 0, y:Float = 0, script:ScriptHandler) {
		super(x, y);
		scrollFactor.set(0, 0);
		#if HSCRIPT_ALLOWED
		scriptPop = script;
		#end
		onPlayerHit = () -> onComboPopUp(PlayState.instance.config.rating, PlayStateConfig.combo);
		onNoteHitMiss = onMissPopup;
	}

	public function onComboPopUp(comboName:String, combo:Int) {
		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop?.callCancellable('onComboPopUp', [comboName, combo]))
			return;
		#end

		killPoolInstant(comboPool);
		killPoolInstant(numberPool);

		final skin = judge?.data?.skin;
		final rating = findRating(r -> r.name == comboName);
		final custom:Dynamic = getSkinData('rating', comboName);

		final style = resolveStyle(custom, skin?.rating, rating, 0.62, -160, -90);
		final path:String = custom?.path ?? findImage([rating?.path], comboName);

		final comboSprite = getFromPool(comboPool);
		setupSprite(comboSprite, path, style, this.x, this.y);
		playStandardPopupTween(comboSprite, true, style.tween);

		if (combo >= (skin?.numbers?.minCombo ?? 10))
			onShowComboNumbers(combo);
	}

	function onShowComboNumbers(combo:Int) {
		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop.callCancellable('onShowComboNumbers', [combo]))
			return;
		#end

		final numbers = judge?.data?.skin?.numbers;
		final comboStr = StringTools.lpad(Std.string(combo), "0", numbers?.minDigits ?? 3);
		final prefix:String = numbers?.path ?? "nums/digit-";

		for (i in 0...comboStr.length) {
			final digit = comboStr.charAt(i);
			final custom:Dynamic = getSkinData('number', digit);

			final style = resolveStyle(custom, numbers, null, 0.38, -150, 0);
			final spacing:Float = custom?.spacing ?? numbers?.spacing ?? 32.0;
			final path:String = custom?.path ?? findImage([prefix + digit], 'nums/digit-$digit');

			final numScore = getFromPool(numberPool);
			setupSprite(numScore, path, style, this.x + (spacing * i) + offsets[0], this.y + offsets[1]);
			playStandardPopupTween(numScore, false, style.tween);
		}
	}

	public function onMissPopup() {
		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop.callCancellable('onMissPopup', []))
			return;
		#end

		killPoolInstant(missPool);

		final skin = judge?.data?.skin;
		final rating = findRating(r -> r.name == "miss");
		final custom:Dynamic = getSkinData('miss', 'miss');

		final style = resolveStyle(custom, skin?.miss, rating, 0.62, -145, -90);
		final path:String = custom?.path ?? findImage([rating?.path, skin?.miss?.path], 'miss');

		final sprite = getFromPool(missPool);
		setupSprite(sprite, path, style, this.x, this.y);
		playStandardPopupTween(sprite, true, style.tween);
	}

	function findRating(match:RatingDataType->Bool):Null<RatingDataType> {
		final list = judge?.data?.ratings;
		if (list != null)
			for (r in list)
				if (match(r))
					return r;
		return null;
	}

	function resolveStyle(custom:Dynamic, section:Null<PopupData>, own:Null<PopupData>, scale:Float, x:Float, y:Float):PopupData {
		final merged:Dynamic = {
			scale: [scale, scale],
			position: [x, y],
			alpha: 1.0,
			visible: true,
			angle: 0.0,
			flipX: false,
			flipY: false,
			antialiasing: true,
			scrollFactor: [scrollFactor.x, scrollFactor.y]
		};
		final layers:Array<Dynamic> = [{antialiasing: judge?.data?.skin?.antialiasing}, section, own, custom];

		for (layer in layers) {
			if (layer == null)
				continue;
			for (field in Reflect.fields(layer)) {
				final value:Dynamic = Reflect.field(layer, field);
				if (value != null)
					Reflect.setField(merged, field, value);
			}
		}

		final s:Dynamic = merged.scale;
		if (s is Float)
			merged.scale = [s, s];
		else if (s.length == 1)
			merged.scale = [s[0], s[0]];

		if (custom?.offsetX != null)
			merged.position = [custom.offsetX, merged.position[1]];
		if (custom?.offsetY != null)
			merged.position = [merged.position[0], custom.offsetY];

		return cast merged;
	}

	function findImage(names:Array<Null<String>>, fallback:String):String {
		final folder:String = judge?.data?.skin?.folder ?? PlayStateConfig.comboSkin;
		final base = 'game/ui/popup/$folder';

		for (name in names) {
			if (name == null || name == "")
				continue;
			for (key in ['$base/$name', name]) {
				final file = Paths.image(key);
				if (file != null && Paths.exists(file))
					return key;
			}
		}

		return '$base/$fallback';
	}

	/**
	 * Configure the visibility, graphic, scale, and position of a sprite in a clean way.
	 */
	@:nullSafety(Off)
	function setupSprite(sprite:FunkinSprite, assetKey:String, data:ObjectData, baseX:Float, baseY:Float) {
		sprite.color = 0xFFFFFFFF;
		sprite.blend = null;
		sprite.shader = null;
		sprite.setPosition(baseX, baseY);

		data.path = assetKey;
		data.folder = null;

		if (Paths.exists(assetKey)) {
			sprite.loadGraphic(assetKey);
			sprite.loadParams(data);
			sprite.scale.set(data.scale[0], data.scale[1]);
			sprite.updateHitbox();
		} else
			sprite.loadProps(data, "");

		final color = data.color != null ? flixel.util.FlxColor.fromString(data.color) : null;
		if (color != null)
			sprite.color = color;
	}

	/*
	 * Effect Bump
	 */
	function playStandardPopupTween(sprite:FunkinSprite, ?isRating:Bool = true, ?tween:TweenData) {
		FlxTween.cancelTweensOf(sprite);

		if (isRating == null)
			isRating = true;

		#if HSCRIPT_ALLOWED
		if (scriptPop?.hasScripts && scriptPop?.call('onPopUpAnimCancel', [sprite, isRating]))
			return;
		#end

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

		final delay:Float = tween?.delay ?? RhythmCore.crochet * (isRating ? 0.001 : 0.002);

		FlxTween.tween(sprite, {alpha: 0}, tween?.duration ?? 0.2, {
			onComplete: function(_) {
				sprite.kill();
			},
			startDelay: delay,
			ease: core.util.EaseUtil.resolveEase(tween?.ease ?? "stepped")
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
		return PlayState.instance?.noteController?.popupImage(type, details);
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

		super.destroy();
	}
}
