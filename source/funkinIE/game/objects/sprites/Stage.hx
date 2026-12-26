package funkinIE.game.objects.sprites;

import flixel.FlxBasic;
import core.graphics.sprites.FunkinSprite;
import core.schema.data.game.objects.StageData;
import flixel.group.FlxGroup.FlxTypedGroup;
import funkinIE.game.controllers.CharacterController;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class Stage extends FlxTypedGroup<FlxBasic> {
	var stage:String = 'stage';

	public var defaultZoom(get, never):Float;

	function get_defaultZoom()
		return stageData?.defaultZoom ?? 1.0;

	public var stageData:StageData;
	public var elements:Array<FunkinSprite> = [];

	public var elementData:Array<StageElement> = [];

	// data already in memory for editor
	var presetData:Null<StageData> = null;

	public var charProps:Map<String, StageElement> = [];
	public var hideGF:Bool = false;

	public var objectMap:Map<String, FunkinSprite> = new Map();

	public var charLayer:FlxTypedGroup<FlxBasic> = new FlxTypedGroup();

	#if HSCRIPT_ALLOWED
	public var stageScript:ScriptHandler;
	#end

	public function new(stage:String, ?data:StageData) {
		super();
		this.stage = stage;
		presetData = data;
		#if HSCRIPT_ALLOWED
		initStageScript();
		#end
		createStage();
	}

	public function getBF():Dynamic
		return getCharacterByRole('bf');

	public function getDad():Dynamic
		return getCharacterByRole('dad');

	public function getGF():Dynamic
		return getCharacterByRole('gf');

	#if HSCRIPT_ALLOWED
	function initStageScript():Void {
		stageScript = new ScriptHandler(this);
		var scriptPath = Paths.script(haxe.io.Path.withoutExtension(modding.vslice.VSlicePaths.rel('stageScriptNew',
			['id' => stage]))) ?? Paths.script(haxe.io.Path.withoutExtension(modding.vslice.VSlicePaths.rel('stageScriptBase', ['id' => stage])));
		if (scriptPath != null)
			stageScript.load(scriptPath);
		stageScript.executeAll();
		stageScript.call('onCreate', []);
	}
	#end

	public function createStage() {
		// hardcoder reference!1
		switch (stage) {
			default:
				stageData = presetData ?? StageDataConfig.parseStageData(stage);
				if (stageData == null)
					return;

				if (stageData.elements == null) {
					Console.log('Stage: WARNING: "$stage" is not a stage format the engine reads, using stage', true);
					stage = 'stage';
					stageData = FormatJson.readJson('${core.assets.Library.baseFolder}/game/stages/stage/stage.json');
					if (stageData == null || stageData.elements == null) {
						stageData = null;
						return;
					}
				}

				hideGF = stageData.hideGF ?? false;
				var charLayerAdded = false;

				for (element in stageData.elements) {
					var type:String = Std.string(element.type ?? 'sprite');

					if (type == 'character') {
						if (!charLayerAdded) {
							add(charLayer);
							charLayerAdded = true;
							#if V_SLICE_SUPPORT
							charLayerZ = element.zIndex ?? 0;
							#end
						} #if V_SLICE_SUPPORT else if ((element.zIndex ?? 0) > charLayerZ)
							charLayerZ = element.zIndex ?? 0; #end
						if (element.id != null)
							charProps.set(element.id, element);
					} else
						createElement(element);
				}

				#if HSCRIPT_ALLOWED
				stageScript.call('postCreate', []);
				#end

				#if V_SLICE_SUPPORT
				if (Lambda.exists(stageData.elements, e -> e.zIndex != null)) {
					sortByZ();
					runVSliceScript();
				}
				#end
		}
	}

	#if V_SLICE_SUPPORT
	var vsliceScript:funkin.play.stage.Stage = null;
	var brokenHooks:Map<String, Bool> = new Map();

	public var charLayerZ(default, null):Int = 0;

	function runVSliceScript():Void {
		try {
			vsliceScript = modding.vslice.VSliceScripts.loadStageScript(this, stage);
		} catch (e:Dynamic) {
			Console.log('V-Slice: could not load the script of "$stage": $e', true);
		}
		if (vsliceScript == null)
			return;

		callVSlice('buildStage', null);
		callVSlice('onCreate', {});
		sortByZ();
		modding.vslice.VSliceHooks.register(vsliceScript);
	}

	// V-Slice passes every character through the stage script -JloorDev
	public function addVSliceCharacter(char:Character, type:String):Void {
		if (vsliceScript == null || char == null)
			return;
		try {
			vsliceScript.addCharacter(funkin.play.character.BaseCharacter.wrap(char), type);
		} catch (err:Dynamic) {
			Console.log('V-Slice: $stage.addCharacter failed: $err', true);
		}
	}

	function callVSlice(hook:String, e:Dynamic):Void {
		if (vsliceScript == null || brokenHooks.exists(hook))
			return;
		try {
			if (hook == 'buildStage')
				vsliceScript.buildStage();
			else
				Reflect.callMethod(vsliceScript, Reflect.field(vsliceScript, hook), [e]);
		} catch (err:Dynamic) {
			brokenHooks.set(hook, true);
			Console.log('V-Slice: $stage.$hook failed, skipping it from now on: $err', true);
		}
	}

	public function addScripted(obj:FlxBasic):Void
		add(obj);

	var extraChars:Map<FlxBasic, Character> = new Map();
	var backdropZ:Map<FlxBasic, Int> = new Map();

	public function addExtraCharacter(char:Character):Void {
		var group = new FlxTypedGroup<FlxBasic>();
		for (layer in char.layers)
			group.add(layer);
		group.add(char);
		extraChars.set(group, char);
		add(group);
		sortByZ();
	}

	public function sortByZ():Void {
		var order = [for (i in 0...members.length) members[i] => i];
		var list = [for (m in members) if (m != null) m];
		haxe.ds.ArraySort.sort(list, (a, b) -> {
			var d = zOf(a) - zOf(b);
			return d != 0 ? d : order.get(a) - order.get(b);
		});
		for (i in 0...list.length)
			members[i] = list[i];
	}

	function zOf(obj:FlxBasic):Int {
		if (obj == charLayer)
			return charLayerZ;
		if (extraChars.exists(obj))
			return extraChars.get(obj).zIndex;
		if (backdropZ.exists(obj))
			return backdropZ.get(obj);
		var z:Dynamic = Reflect.getProperty(obj, 'zIndex');
		return z != null ? Std.int(z) : 0;
	}
	#end

	public function getCharacterByRole(role:String):Null<Character> {
		var ctrl = funkinIE.game.PlayState.instance?.chars;
		if (ctrl == null)
			return null;
		if (CharacterController.namesPlayer.contains(role))
			return ctrl.boyfriend;
		if (CharacterController.namesOpponent.contains(role))
			return ctrl.dad;
		if (CharacterController.namesGf.contains(role))
			return ctrl.gf;

		for (m in charLayer.members) {
			var c = Std.downcast(m, Character);
			if (c != null && c.id == role)
				return c;
		}
		return null;
	}

	// order: chart ID, character name, their JSON IDs, and finally the role
	public function findCharProps(char:FunkinSprite, id:String, ?role:String):Null<StageElement> {
		var names:Array<String> = [id];

		var character = Std.downcast(char, Character);
		if (character != null) {
			names.push(character.curCharacter);
			var aliases = character.characterData?.meta?.ids;
			if (aliases != null)
				names = names.concat(aliases);
		}

		for (name in names)
			if (charProps.exists(name))
				return charProps.get(name);

		if (role != null)
			for (group in [
				CharacterController.namesPlayer,
				CharacterController.namesOpponent,
				CharacterController.namesGf
			])
				if (group.contains(role))
					for (name in group)
						if (charProps.exists(name))
							return charProps.get(name);

		return null;
	}

	public function applyCharProps(char:FunkinSprite, id:String, ?role:String) {
		var props = findCharProps(char, id, role);
		if (props == null) {
			Console.log('Not exist chars $id', true);
			return;
		}

		if (props.position != null) {
			#if V_SLICE_SUPPORT
			if (modding.vslice.VSlice.isActive() && modding.mods.ModData.ModConfig.apiMods.startsWith('0.9.')) {
				var x = props.position[0];
				var y = props.position[1];
				var body = Std.isOfType(char, Character) ? cast(char, Character).layers[0] : null;
				if (props.anchorFeet == true && body != null) {
					body.updateHitbox();
					x -= body.width * 0.5;
					y -= body.height;
				}
				char.setPosition(x, y);
			} else {
			#end
				var x = props.position[0];
				var y = props.position[1];
				var body = Std.isOfType(char, Character) ? cast(char, Character).layers[0] : null;
				if (props.anchorFeet == true && body != null) {
					x -= body.width * 0.5;
					y -= body.height;
				}
				char.setPosition(char.x + x, char.y + y);
			#if V_SLICE_SUPPORT
			}
			#end
		}

		if (props.alpha != null && Std.isOfType(char, Character))
			for (layer in cast(char, Character).layers)
				layer.alpha = props.alpha;
	}

	function createElement(element:StageElement) {
		var type:String = Std.string(element.type ?? 'sprite');
		switch (type) {
			case 'animated' | 'sprite':
				var sprite:FunkinSprite;
				#if V_SLICE_SUPPORT
				if (element.zIndex != null) {
					var prop = new funkin.play.stage.StageProp(0, 0);
					prop.zIndex = element.zIndex;
					prop.danceEvery = element.props?.danceEvery ?? 0;
					prop.bopAnims = element.props?.bopAnims;
					sprite = prop;
				}
				else {
				#end
					sprite = new FunkinSprite();
				#if V_SLICE_SUPPORT
				}
				#end
				sprite.loadProps(element.props, 'game/stages');
				elements.push(sprite);
				elementData.push(element);
				add(sprite);

				if (element.props?.name != null)
					objectMap.set(element.props.name, sprite);

			case 'backdrop':
				var sprite = new core.graphics.sprites.FunkinBackdrop(0, 0);
				sprite.loadProps(element.props, 'game/stages');
				if (element.props.velocityX != null)
					sprite.velocityX = element.props.velocityX;
				if (element.props.velocityY != null)
					sprite.velocityY = element.props.velocityY;
				if (element.props.repeatX != null)
					sprite.repeatX = element.props.repeatX;
				if (element.props.repeatY != null)
					sprite.repeatY = element.props.repeatY;
				elements.push(sprite);
				elementData.push(element);
				#if V_SLICE_SUPPORT
				if (element.zIndex != null)
					backdropZ.set(sprite, element.zIndex);
				#end
				add(sprite);

				if (element.props?.name != null)
					objectMap.set(element.props.name, sprite);
			case 'graphic' | 'solid':
				var sprite:FunkinSprite = new FunkinSprite();
				#if V_SLICE_SUPPORT
				if (element.zIndex != null) {
					var prop = new funkin.play.stage.StageProp(0, 0);
					prop.zIndex = element.zIndex;
					sprite = prop;
				}
				#end
				sprite.loadSolidGraphic(element.props);
				elements.push(sprite);
				elementData.push(element);
				add(sprite);

				if (element.props?.name != null)
					objectMap.set(element.props.name, sprite);

			case 'sound':
				if (element.audio?.path != null)
					core.schema.data.extensions.AudioData.AudioConfig.playElementAudio(element.audio, 'game/stages/');
			default:
				Console.log('Element Type Unknown $type', true);
		}
	}

	public function getObject(name:String):FunkinSprite {
		return objectMap.get(name);
	}

	public function postRewind():Void {
		#if HSCRIPT_ALLOWED
		if (stageScript.hasScripts)
			stageScript.call('postRewind', []);
		#end
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		#if V_SLICE_SUPPORT
		if (vsliceScript != null) {
			modding.vslice.VSliceHooks.call(vsliceScript, 'update', elapsed);
			modding.vslice.VSliceHooks.call(vsliceScript, 'onUpdate', modding.vslice.VSliceHooks.event('UPDATE', {elapsed: elapsed}));
		}
		#end
		#if HSCRIPT_ALLOWED
		if (stageScript.hasScripts)
			stageScript.call('onUpdate', [elapsed]);
		#end
	}

	public function onBeatHit(beat:Float):Void {
		for (el in elements) {
			if (Std.isOfType(el, funkin.play.stage.StageProp))
				cast(el, funkin.play.stage.StageProp).beatDance(beat);
		}
		#if V_SLICE_SUPPORT
		for (char in extraChars)
			if (char.danceEvery <= 0 || beat % char.danceEvery == 0)
				char.dance();
		modding.vslice.VSliceHooks.call(vsliceScript, 'onBeatHit', modding.vslice.VSliceHooks.event('BEAT_HIT', {beat: beat}));
		#end
		#if HSCRIPT_ALLOWED
		stageScript.call('onBeatHit', [beat]);
		#end
	}

	public function onStepHit(step:Int):Void {
		#if HSCRIPT_ALLOWED
		stageScript.call('onStepHit', [step]);
		#end
		#if V_SLICE_SUPPORT
		modding.vslice.VSliceHooks.call(vsliceScript, 'onStepHit', modding.vslice.VSliceHooks.event('STEP_HIT', {step: step}));
		#end
	}

	override public function destroy() {
		#if V_SLICE_SUPPORT
		modding.vslice.VSliceHooks.unregister(vsliceScript);
		callVSlice('onDestroy', {});
		if (vsliceScript != null && funkin.play.PlayState.instance?.currentStage == vsliceScript)
			funkin.play.PlayState.instance.currentStage = null;
		vsliceScript = null;
		brokenHooks = null;
		extraChars = null;
		#end
		#if HSCRIPT_ALLOWED
		stageScript.call('onDestroy', []);
		stageScript.destroy();
		stageScript = null;
		#end
		if (objectMap != null) {
			objectMap.clear();
			objectMap = null;
		}
		for (element in elements)
			element.destroy();
		elements = null;
		elementData = null;
		charProps = null;
		charLayer.destroy();
		charLayer = null;
		super.destroy();
	}
}
