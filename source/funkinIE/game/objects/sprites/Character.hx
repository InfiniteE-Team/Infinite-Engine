package funkinIE.game.objects.sprites;

import flixel.math.FlxPoint;
#if V_SLICE_SUPPORT
import modding.vslice.VSliceHooks;
#end
import core.graphics.sprites.FunkinSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import core.schema.data.game.CharacterData;

class Character extends modding.scripting.types.sprites.ScriptedSpriteGroup {
	public var curCharacter:String = 'infinite';
	public var editorMode:Bool = false;

	public var characterData:CharacterData;
	public var layers:Array<FunkinSprite> = [];

	public var indexGroup:FlxTypedGroup<flixel.FlxBasic> = null;

	public var layerMap:Map<String, FunkinSprite> = new Map();

	public var isPlayer(default, set):Bool = false;

	function set_isPlayer(v:Bool):Bool {
		if (isPlayer == v)
			return v;
		isPlayer = v;
		applyPlayerFlip();
		return v;
	}

	public var isSing:Bool = false;
	public var isMiss:Bool = false;

	public var idleAfterSing:Bool = true;

	public var singCountTime:Float = 0;

	// is special animation yep
	public var isSpecial:Bool = false;

	var singTime:Float = 2;

	static final SKIP_PREFIXES:Array<String> = ['sing', 'idle', 'dance', 'miss', 'bop', 'sad'];

	static final CHAR_ANIMS:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public static function getCharAnim(direction:Int):String
		return CHAR_ANIMS[direction % CHAR_ANIMS.length];

	public function new(id:String, ?curCharacter:String = 'bf', ?x:Float = 0, ?y:Float = 0) {
		super(id, x, y);
		this.curCharacter = curCharacter;
		#if HSCRIPT_ALLOWED
		initScript('game/characters/$curCharacter/$curCharacter');
		#end
		loadSprite();
	}

	public function loadSprite() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onCreateSprite', []))
			return;
		#end

		switch (curCharacter) {
			// case 'bf':  hardcoder reference!1
			default:
				characterData = CharacterDataConfig.parseCharacterData(curCharacter);

				var gameplayPos = characterData.gameplay;
				idleAfterSing = gameplayPos.idleAfterSing ?? true;
				singTime = gameplayPos.singTime ?? 2;

				var camOff = gameplayPos.cameraOffset;
				cameraOffset = {x: camOff != null ? (camOff[0] ?? 0) : 0, y: camOff != null ? (camOff[1] ?? 0) : 0};
				if (gameplayPos.position != null)
					setPosition(gameplayPos.position[0] ?? 0, gameplayPos.position[1] ?? 0);

				if (characterData.render.layers != null) {
					for (layer in characterData.render.layers) {
						var sprite = new FunkinSprite(0, 0);
						sprite.loadProps(layer, 'game/characters');
						layers.push(sprite);
						if (layer.name != null)
							layerMap.set(layer.name, sprite);
					}
				}
		}

		applyPlayerFlip();
		#if V_SLICE_SUPPORT
		attachVSlice();
		#end

		// without a firstAnim the atlas shows its bare frame until the first dance -JloorDev
		if (layers.length > 0 && (layers[0].currentAnim == null || layers[0].currentAnim == '')) {
			var start = existsAnim('danceLeft') ? 'danceLeft' : 'idle';
			if (existsAnim(start))
				playAnimRaw(start, true);
		}

		#if HSCRIPT_ALLOWED
		script.call('postCreate', []);
		#end
	}

	public function applyPlayerFlip():Void {
		var flipForPlayer = isPlayer && characterData?.meta?.flipAsPlayer == true;
		for (i in 0...layers.length) {
			var baseFlip = characterData?.render?.layers[i]?.flipX == true;
			layers[i].flipX = baseFlip != flipForPlayer;
		}
	}

	public function getLayer(name:String):FunkinSprite
		return layerMap.get(name);

	override public function update(elapsed:Float):Void {
		super.update(elapsed);

		if (!editorMode) {
			var renderLayers = characterData.render.layers;
			for (i in 0...layers.length) {
				var pos = renderLayers[i].position;
				layers[i].setPosition(x + (pos != null ? pos[0] : 0), y + (pos != null ? pos[1] : 0));
			}
		}

		if (isSpecial && layers.length > 0) {
			var cur = layers[0].currentAnim;
			if (cur != specialAnimName || layers[0].isFinished(cur)) {
				isSpecial = false;
				specialAnimName = null;
				if (layers[0].isFinished(cur))
					dance();
			}
		}

		#if V_SLICE_SUPPORT
		if (vslice != null && layers.length > 0) {
			var cur = layers[0].currentAnim;
			if (cur != vsliceAnim) {
				vsliceAnim = cur;
				vsliceFinished = false;
			}
			var finished = cur != null && cur != '' && layers[0].isFinished(cur);
			if (finished && !vsliceFinished)
				VSliceHooks.call(vslice, 'onAnimationFinished', cur);
			vsliceFinished = finished;
		}
		#end

		if ((isSing || isMiss) && !isSpecial) {
			singCountTime += elapsed;
			if (singCountTime >= singTime * (RhythmCore.crochet / 1000.0)) {
				isSing = false;
				isMiss = false;
				singCountTime = 0;
			}
		}

		#if HSCRIPT_ALLOWED
		script.call('postUpdate', [elapsed]);
		#end
	}

	public function changeCharacter(newCharacter:String):Void {
		if (newCharacter == curCharacter)
			return;

		var camIndex:Array<flixel.FlxCamera> = null;
		for (layer in layers) {
			if (layer != null) {
				camIndex = layer.cameras;
				break;
			}
		}

		for (layer in layers) {
			if (layer != null) {
				if (indexGroup != null)
					indexGroup.remove(layer, true);
				layer.kill();
				layer.destroy();
			}
		}

		layers = [];
		layerMap.clear();

		curCharacter = newCharacter;
		setPosition(0, 0);
		isDancing = false;
		bopAnimExists = false;
		isSpecial = false;
		isSing = false;
		isMiss = false;
		singCountTime = 0;
		specialAnimName = null;

		#if HSCRIPT_ALLOWED
		if (script != null)
			script.destroy();
		initScript('characters/$curCharacter');
		#end

		loadSprite();

		if (camIndex != null) {
			var at:Int = indexGroup.members.indexOf(this);
			for (layer in layers) {
				if (camIndex != null)
					layer.cameras = camIndex;
				if (at >= 0) {
					indexGroup.insert(at, layer);
					at++;
				} else
					indexGroup.add(layer);
			}
		}
	}

	var specialAnimName:String = null;

	function isSpecialAnimName(name:String):Bool {
		if (name == null)
			return false;
		var lower = name.toLowerCase();
		for (prefix in SKIP_PREFIXES)
			if (lower.startsWith(prefix))
				return false;
		return true;
	}

	override public function playAnim(name:String, ?force:Bool = true) {
		var special = isSpecialAnimName(name);

		if (!special) {
			isSpecial = false;
			specialAnimName = null;
		}

		#if V_SLICE_SUPPORT
		if (vslice != null && !vsliceBroken.exists('playAnimation')) {
			vsliceAnim = '';
			try {
				vslice.playAnimation(name, force);
			} catch (e:Dynamic) {
				vsliceFailed('playAnimation', e);
				playAnimRaw(name, force);
			}
		} else
		#end
		playAnimRaw(name, force);

		if (special) {
			isSpecial = true;
			isSing = false;
			isMiss = false;
			singCountTime = 0;
			specialAnimName = layers.length > 0 ? layers[0].currentAnim : name;
		}
	}

	public function playAnimRaw(name:String, ?force:Bool = true) {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onPlayAnim', [name, force]))
			return;
		#end

		if (characterData.render.layers != null) {
			for (layer in layers)
				layer.playAnim(name, force);
		}
	}

	override public function isFinished(anim:String):Bool {
		if (layers == null || layers.length == 0)
			return false;
		return layers[0].isFinished(anim);
	}

	public var cameraOffset:Point = {x: 0, y: 0};

	static final camPoint = FlxPoint.get();

	// camera
	public function getCamPosition():Point {
		var mid = (layers != null && layers.length > 0) ? layers[0].getMidpoint() : getMidpoint();
		camPoint.set(mid.x + cameraOffset.x, mid.y + cameraOffset.y);
		mid.putWeak();
		return {x: camPoint.x, y: camPoint.y};
	}

	public function getCameraMovementPose(?intensity:Float = 30):Point {
		var anim = (layers != null && layers.length > 0) ? layers[0].currentAnim : '';
		if (isMiss || anim == null || anim.indexOf('miss') != -1)
			return {x: 0, y: 0};

		return {
			x: anim.indexOf('LEFT') != -1 ? -intensity : (anim.indexOf('RIGHT') != -1 ? intensity : 0),
			y: anim.indexOf('UP') != -1 ? -intensity : (anim.indexOf('DOWN') != -1 ? intensity : 0)
		};
	}

	var isDancing:Bool = false;
	var bopAnimExists:Bool = false;

	override public function dance() {
		if (isSpecial || isMiss || (!idleAfterSing || isSing) || singCountTime > 0)
			return;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onDance', [isDancing]))
			return;
		#end

		#if V_SLICE_SUPPORT
		if (vslice != null && !vsliceBroken.exists('dance')) {
			try {
				vslice.dance(false);
				return;
			} catch (e:Dynamic) {
				vsliceFailed('dance', e);
			}
		}
		#end

		for (layer in characterData.render.layers) {
			if (layer.bopAnims != null) {
				if (existsAnim(layer.bopAnims[0])) {
					bopAnimExists = true;
					playAnim(layer.bopAnims[0]);
				}
			}
		}

		if (bopAnimExists)
			return;

		if (existsAnim('danceLeft') && existsAnim('danceRight')) {
			isDancing = !isDancing;
			playAnim(isDancing ? 'danceLeft' : 'danceRight', true);
		} else if (existsAnim('idle'))
			playAnim('idle', false);
	}

	override public function existsAnim(name:String):Bool {
		if (layers == null || layers.length == 0)
			return false;
		return layers[0].existsAnim(name);
	}

	// helper color in layers
	override public function setColorTransform(redMultiplier:Float = 1, greenMultiplier:Float = 1, blueMultiplier:Float = 1, alphaMultiplier:Float = 1,
			redOffset:Float = 0, greenOffset:Float = 0, blueOffset:Float = 0, alphaOffset:Float = 0):Void {
		super.setColorTransform(redMultiplier, greenMultiplier, blueMultiplier, alphaMultiplier, redOffset, greenOffset, blueOffset, alphaOffset);
		if (layers == null)
			return;
		for (layer in layers) {
			if (layer != null)
				layer.setColorTransform(redMultiplier, greenMultiplier, blueMultiplier, alphaMultiplier, redOffset, greenOffset, blueOffset, alphaOffset);
		}
	}

	override public function destroy() {
		#if V_SLICE_SUPPORT
		detachVSlice();
		#end
		for (layer in layers)
			layer.destroy();
		layers = [];
		layerMap = null;
		super.destroy();
	};

	// V-Slice Support
	public var zIndex:Int = 0;
	public var danceEvery:Float = 1;
	public var characterId(get, never):String;
	public var cameraFocusPoint(get, never):FlxPoint;

	function get_characterId():String
		return curCharacter;

	function get_cameraFocusPoint():FlxPoint {
		var p = getCamPosition();
		return FlxPoint.weak(p.x, p.y);
	}

	public function playAnimation(name:String, restart:Bool = false, ignoreOther:Bool = false, reversed:Bool = false):Void
		playAnim(name, restart);

	#if V_SLICE_SUPPORT
	public var vslice:funkin.play.character.BaseCharacter = null;

	var vsliceAnim:String = '';
	var vsliceBroken:Map<String, Bool> = new Map();

	function vsliceFailed(method:String, e:Dynamic):Void {
		vsliceBroken.set(method, true);
		Console.log('V-Slice: $curCharacter.$method failed, using the engine one from now on: $e', true);
	}

	var vsliceFinished:Bool = false;

	function attachVSlice():Void {
		detachVSlice();
		if (editorMode || !modding.vslice.VSlice.isActive() || !Std.isOfType(FlxG.state, funkinIE.game.PlayState))
			return;
		vslice = modding.vslice.VSliceScripts.attachCharacter(this);
		VSliceHooks.register(vslice);
		VSliceHooks.call(vslice, 'onCreate', VSliceHooks.event('CREATE'));
	}

	function detachVSlice():Void {
		if (vslice == null)
			return;
		VSliceHooks.call(vslice, 'onDestroy', VSliceHooks.event('DESTROY'));
		VSliceHooks.unregister(vslice);
		vslice.host = null;
		vslice = null;
	}
	#end
	//
}
