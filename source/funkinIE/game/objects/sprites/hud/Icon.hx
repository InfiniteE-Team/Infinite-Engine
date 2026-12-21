package funkinIE.game.objects.sprites.hud;

import flixel.math.FlxMath;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import core.schema.data.game.objects.CharacterData;

class Icon extends modding.scripting.types.sprites.ScriptedSprite {
	/**
	 * The size of a non-pixel icon when using the legacy format.
	 * Remember, modern icons can be any size.
	 */
	static inline var HEALTH_ICON_SIZE:Float = 150;

	public var bumpInBeats:Bool = true;
	public var baseScale:Float = 1;
	public var targetScaleX:Float = 1;
	public var targetScaleY:Float = 1;
	public var stepTempo:Float = 2;
	public var zIndex:Int = 0;

	public var isPlayer:Bool = false;
	public var losingThreshold:Float = 0.4;
	public var healthOffsetX:Float = 0;

	var isLosing:Bool = false;
	var bopTween:Null<FlxTween> = null;

	/*
	 * Apply the "bop" animation once every X beats. 
	 * Defaults to once per beat.
	 */
	public var bopEvery(get, set):Int;

	function get_bopEvery():Int
		return bumpInBeats ? Std.int(stepTempo * 4) : 0;

	function set_bopEvery(v:Int):Int {
		bumpInBeats = v > 0;
		if (v > 0)
			stepTempo = Math.max(1, v / 4);
		return v;
	}

	public function new(isPlayer:Bool, ?characterData:CharacterData, ?sprite:String = 'face') {
		super();
		this.isPlayer = isPlayer;
		healthOffsetX = isPlayer ? 55 : -55;
		#if HSCRIPT_ALLOWED
		var iconScriptPath:String = (characterData != null && characterData.icon != null && characterData.icon.props != null) ? characterData.icon.props.name : (sprite ?? 'face');
		initScript('game/characters/$sprite/$iconScriptPath-icon');
		#end
		updateIcon(isPlayer, characterData, sprite);
	}

	public function updateIcon(isPlayer:Bool, characterData:CharacterData, ?sprite:String) {
		this.isPlayer = isPlayer;
		healthOffsetX = isPlayer ? 55 : -55;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onCreateSprite', []))
			return;
		#end

		switch (characterData) {
			// hardcode reference lel
			default:
				if (characterData != null && characterData.icon != null) {
					var iconData = FormatJson.getIconDataPlaceholder(characterData.icon);

					bumpInBeats = iconData.bumpInBeats;
					stepTempo = iconData.stepTempo;

					if (iconData.props != null) {
						iconData.props.position ??= [0, 0];
						setPosition(iconData.props.position[0], iconData.props.position[1]);
						loadProps(iconData.props, 'game/characters/$sprite');
						if (frameWidth > 0) {
							if (iconData.size != null)
								baseScale = iconData.size / frameWidth;
							else if (iconData.props.scale != null && iconData.props.scale.length > 0)
								baseScale = iconData.props.scale[0];
							else
								baseScale = 1.0;
							syncTargetScale();
							snapToTargetSize();
						}
					} else {
						loadProps(defaultProps(sprite), 'game/characters/$sprite');
						syncTargetScale();
						snapToTargetSize();
					}
				} else {
					var defaultData = FormatJson.getIconDataPlaceholder(null);

					bumpInBeats = defaultData.bumpInBeats;
					stepTempo = defaultData.stepTempo;

					loadProps(defaultProps(sprite), 'game/characters/$sprite');
					syncTargetScale();
					snapToTargetSize();
				}

				flipX = isPlayer != (characterData?.icon?.props?.flipX == true);
				antialiasing = SaveData.data.antialiasing;
		}

		#if HSCRIPT_ALLOWED
		script.call('postCreate', []);
		#end
	}

	function syncTargetScale():Void {
		if (frameWidth > 0 && frameHeight > 0) {
			var ratio = frameWidth > frameHeight ? (HEALTH_ICON_SIZE / frameWidth) : (HEALTH_ICON_SIZE / frameHeight);
			targetScaleX = ratio * baseScale;
			targetScaleY = ratio * baseScale;
		} else {
			targetScaleX = baseScale;
			targetScaleY = baseScale;
		}
	}

	public function snapToTargetSize():Void {
		cancelBopTween();
		scale.set(targetScaleX, targetScaleY);
		updateHitbox();
	}

	public function bump(intensity:Float = 1.2, duration:Float = 0.25):Void {
		cancelBopTween();
		scale.set(targetScaleX * intensity, targetScaleY * intensity);
		bopTween = FlxTween.tween(scale, {x: targetScaleX, y: targetScaleY}, duration, {
			ease: FlxEase.quadOut,
			onComplete: _ -> bopTween = null
		});
	}

	function cancelBopTween():Void {
		if (bopTween != null) {
			bopTween.cancel();
			bopTween = null;
		}
	}

	public function updateState(elapsed:Float, health:Float):Void {
		var losing = isPlayer ? (health < losingThreshold) : (health > (2.0 - losingThreshold));
		if (losing != isLosing) {
			isLosing = losing;
			playAnim(losing ? 'losing' : 'normal');
		}
	}

	public function followHealthBar(centerX:Float, barY:Float, lerpVal:Float, instant:Bool = false):Void {
		var baseW = frameWidth * targetScaleX;
		var baseH = frameHeight * targetScaleY;
		var targetX = centerX - baseW * 0.5 + healthOffsetX;
		var targetY = barY - baseH * 0.5;

		x = instant ? targetX : FlxMath.lerp(x, targetX, lerpVal);
		y = targetY;
	}

	public function onBeatHit(beat:Float, ?danceEveryOverride:Null<Float>, ?beatDuration:Float):Void {
		if (!bumpInBeats)
			return;
		var every = danceEveryOverride != null ? Math.max(1, danceEveryOverride) : stepTempo;
		if (Math.floor(beat % every) == 0) {
			var duration = beatDuration != null ? Math.min(0.35, beatDuration * 0.5) : 0.25;
			bump(1.2, duration);
		}
	}

	override public function destroy():Void {
		cancelBopTween();
		super.destroy();
	}

	static function defaultProps(sprite:String):core.schema.data.extensions.SpriteData.ObjectData {
		return {
			name: 'default',
			path: sprite ?? 'face',
			position: [0.0, 0.0],
			firstAnim: 'normal',
			frameScale: [150, 150],
			anims: [
				{
					name: 'normal',
					indices: [0],
					looped: false,
					framerate: 24
				},
				{
					name: 'losing',
					indices: [1],
					looped: false,
					framerate: 24
				}
			]
		};
	}
}
