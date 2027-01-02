package core.graphics.sprites;

import core.system.Memory;
import flixel.util.FlxColor;
import flixel.math.FlxPoint;
import animate.FlxAnimateFrames;
import openfl.display.BlendMode;
import core.schema.data.extensions.SpriteData.ObjectData;
import core.schema.data.extensions.SpriteData.AnimData;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.graphics.frames.FlxTileFrames;
import flixel.graphics.frames.FlxAtlasFrames;
import core.graphics.shaders.CustomShader;

/**
 * Extended sprite class built on top of `FlxAnimate` that serves as the primary
 * sprite manager for the engine.
 *
 * Unifies runtime asset loading (Adobe Animate, Sparrow, TexturePacker, LibGDX, and
 * static images), data-driven `ObjectData` configuration, multi-atlas merging, and
 * per-animation offsets/flips into a single component.
 */
class FunkinSprite extends animate.FlxAnimate {
	public var offsets:Map<String, Point> = new Map();

	public var animFlips:Map<String, {x:Bool, y:Bool}> = new Map();

	var baseFlipX:Bool = false;
	var baseFlipY:Bool = false;
	private var applyingAnimFlip:Bool = false;

	public static var cacheOffsets = new Map<String, Map<String, Int>>();

	var suffixes:Map<String, String> = new Map();

	var assetLoaded:Bool = false;

	// Tracks the last anim played — DO NOT use anim.name (FlxAnimateController),
	// that only updates for Adobe Animate atlas sprites, not Sparrow.
	public var currentAnim:String = '';

	static var missingAnims:Array<String> = [];
	static var missingAssets:Array<String> = [];

	public function new(?x:Float = 0, ?y:Float = 0, ?usesLoadProps:Bool = false) {
		super(x, y);
		if (usesLoadProps) {
			assetLoaded = true;
			@:privateAccess
			this._frame = null;
			this.graphic = null;
		}
	}

	override public function updateHitbox() {
		super.updateHitbox();
	}

	// RUNTIME LOAD GRAPHICS IMAGES!111!
	override public function loadGraphic(graphic:flixel.system.FlxAssets.FlxGraphicAsset, animated = false, frameWidth = 0, frameHeight = 0, unique = false,
			?key:String):flixel.FlxSprite {
		if ((graphic is String)) {
			var path:String = cast graphic;
			if (path != null && Paths.exists(path)) {
				if (Paths.exists('$path/Animation.json')) {
					frames = cast FlxAnimateFrames.fromAnimate(path);
					assetLoaded = true;
					return this;
				}

				var flxGraphic = Memory.getGraphic(path);
				if (flxGraphic == null)
					return super.loadGraphic(graphic, animated, frameWidth, frameHeight, unique, key);

				var xmlPath = path.substr(0, path.lastIndexOf('.')) + '.xml';
				if (Paths.exists(xmlPath)) {
					frames = FlxAtlasFrames.fromSparrow(flxGraphic, Paths.readText(xmlPath));
					assetLoaded = true;
					return this;
				}

				var jsonPath = path.substr(0, path.lastIndexOf('.')) + '.json';
				if (Paths.exists(jsonPath) && core.util.SpriteUtil.isAtlasJson(jsonPath)) {
					frames = FlxAtlasFrames.fromTexturePackerJson(flxGraphic, Paths.readText(jsonPath));
					assetLoaded = true;
					return this;
				}

				var txtPath = path.substr(0, path.lastIndexOf('.')) + '.txt';
				if (Paths.exists(txtPath)) {
					frames = FlxAtlasFrames.fromLibGdx(flxGraphic, Paths.readText(txtPath));
					assetLoaded = true;
					return this;
				}

				return super.loadGraphic(flxGraphic, animated, frameWidth, frameHeight, unique, key ?? path);
			}
		}
		return super.loadGraphic(graphic, animated, frameWidth, frameHeight, unique, key);
	}

	static inline function joinPath(folder:String, file:String):String
		return folder == '' ? file : '$folder/$file';

	var baseOffset:Point = {x: 0, y: 0};

	public function loadProps(props:ObjectData, path:String):Void {
		if (props.folder != null)
			path = props.folder;
		var assetPath = joinPath(path, props.path);

		var loaded = Paths.animated(assetPath);

		if (loaded == null) {
			if (!missingAssets.contains(assetPath)) {
				Console.log('FunkinSprite could not load asset "$assetPath"');
				missingAssets.push(assetPath);
			}
			return;
		}

		var isSimpleImage = (loaded is String) || (loaded is flixel.graphics.FlxGraphic);
		var isAnimate = false;

		if (isSimpleImage) {
			if (props.frameScale != null) {
				loadGraphic(loaded, true, props.frameScale[0], props.frameScale[1]);
			} else {
				loadGraphic(loaded);
			}
		} else {
			if (!(loaded is FlxFramesCollection)) {
				Console.log('FunkinSprite: "$assetPath" returned unexpected type ${Type.getClassName(Type.getClass(loaded))}');
				return;
			}
			var newFrames:FlxFramesCollection = cast loaded;
			var isAnim = (newFrames is FlxAnimateFrames);

			if (newFrames == null || newFrames.parent == null || newFrames.frames == null) {
				if (isAnim) {
					switch (core.util.SpriteUtil.resolveAnimatedSource(assetPath)) {
						case Animate(folder):
							newFrames = cast FlxAnimateFrames.fromAnimate(folder);
						default:
					}
				}
				if (newFrames == null || newFrames.parent == null || newFrames.frames == null) {
					Console.log('FunkinSprite: "$assetPath" has invalid/destroyed FlxFramesCollection (isAnimate:$isAnim)');
					return;
				}
			}

			if (this.animation == null) {
				Console.log('FunkinSprite: sprite animation controller is null when loading "$assetPath"');
				return;
			}
			frames = newFrames;
			isAnimate = isAnim;
		}

		var filePathOffsets:Map<String, Int> = new Map();

		if (!isSimpleImage && !isAnimate && props.anims != null)
			filePathOffsets = loadAtlasOffsets(props, path);

		if (isAnimate && props.anims != null)
			loadAnimateFilePaths(props, path);

		for (anim in props.anims ?? []) {
			var suffix = anim.suffix ?? '';
			var fullAnimName = anim.name + suffix;
			suffixes.set(anim.name, suffix);
			_registerAnim(fullAnimName);

			if (anim.offsets != null)
				offsets.set(fullAnimName, {x: anim.offsets[0], y: anim.offsets[1]});

			if (anim.flipX != null || anim.flipY != null)
				animFlips.set(fullAnimName, {x: anim.flipX ?? false, y: anim.flipY ?? false});

			if (isSimpleImage) {
				animation.add(fullAnimName, anim.indices, anim.framerate, anim.looped);
				continue;
			}

			var hasIndices = anim.indices?.length > 0;
			var animPath = getAnimFilePath(anim);
			var offset = animPath != null ? (filePathOffsets.get(animPath) ?? 0) : 0;

			var finalIndices:Array<Int> = null;
			if (hasIndices) {
				finalIndices = offset > 0 ? anim.indices.map(i -> i + offset) : anim.indices;
			}

			if (anim.frameScale != null && animPath != null && finalIndices != null && !isAnimate) {
				animation.add(fullAnimName, finalIndices, anim.framerate ?? 24, anim.looped ?? true);
				continue;
			}

			var targetPrefix = (anim.prefix != null && anim.prefix != "") ? anim.prefix : anim.name;

			addAnim(fullAnimName, targetPrefix, anim.framerate ?? 24, anim.looped ?? true, finalIndices);
		}

		loadParams(props);
		if (props.scale != null)
			scale.set(props.scale[0], props.scale[1]);
		if (props.firstAnim != null)
			playAnim(props.firstAnim, true);
		updateHitbox();
		if (props.keepHitboxOffset == true) {
			baseOffset = {x: offset.x, y: offset.y};
			activeOffsets(getAnimOffset());
		}

		Memory.uploadToVRAM(graphic); // clears RAM to use only the memory in VRAM

		assetLoaded = true;
	}

	public function addAnim(name:String, prefix:String, fps:Float = 24, looped:Bool = true, ?indices:Array<Int>):Void {
		var hasIndices:Bool = indices != null && indices.length > 0;
		var isSymbol = false;
		if (frames is FlxAnimateFrames)
			isSymbol = hasFrameLabel(prefix) || cast(frames, FlxAnimateFrames).getSymbol(prefix) != null;

		if (isSymbol) {
			if (hasFrameLabel(prefix)) {
				if (hasIndices)
					this.anim.addByFrameLabelIndices(name, prefix, indices, fps, looped);
				else
					this.anim.addByFrameLabel(name, prefix, fps, looped);
			} else {
				if (hasIndices)
					this.anim.addBySymbolIndices(name, prefix, indices, fps, looped);
				else
					this.anim.addBySymbol(name, prefix, fps, looped);
			}
		} else if (hasIndices) {
			if (prefix != null && prefix != "")
				animation.addByIndices(name, prefix, indices, "", fps, looped);
			else
				animation.add(name, indices, Std.int(fps), looped);
		} else {
			animation.addByPrefix(name, prefix, fps, looped);
		}
	}

	function hasFrameLabel(name:String):Bool {
		try {
			final tl:animate.internal.Timeline = this.library.timeline;
			if (tl != null)
				for (layer in tl.layers)
					for (frame in layer.frames)
						if (frame.name != null && frame.name.rtrim() == name)
							return true;

			@:privateAccess
			final collections = this.library.addedCollections;
			if (collections != null) {
				for (col in collections) {
					@:privateAccess
					final colTl:animate.internal.Timeline = col.timeline;
					if (colTl == null)
						continue;
					for (layer in colTl.layers)
						for (frame in layer.frames)
							if (frame.name != null && frame.name.rtrim() == name)
								return true;
				}
			}
		} catch (_) {}
		return false;
	}

	private function loadAtlasOffsets(props:ObjectData, path:String):Map<String, Int> {
		var assetPath = joinPath(path, props.path);
		if (cacheOffsets.exists(assetPath))
			return cacheOffsets.get(assetPath);

		var offsets = new Map<String, Int>();
		var atlas = cast(frames, FlxAtlasFrames);
		var merged = new Map<String, Bool>();

		for (anim in props.anims) {
			var animPath = getAnimFilePath(anim);
			if (animPath == null || animPath == props.path || merged.exists(animPath))
				continue;
			merged.set(animPath, true);

			var extra = Paths.getAnimated(joinPath(path, animPath));
			if (extra == null)
				continue;

			if (extra is FlxAtlasFrames) {
				offsets.set(animPath, atlas.frames.length);
				atlas.addAtlas(cast extra);
			} else if (extra is String || extra is flixel.graphics.FlxGraphic) {
				var fScale = getAnimFrameScale(props.anims, animPath);
				if (fScale == null)
					continue;
				var tileGraphic:flixel.graphics.FlxGraphic = (extra is String) ? Memory.getGraphic(cast(extra, String)) : cast extra;
				var tileFrames = FlxTileFrames.fromGraphic(tileGraphic, FlxPoint.get(fScale[0], fScale[1]));
				var offsetIdx = atlas.frames.length;
				for (frame in (tileFrames.frames : Array<Dynamic>))
					atlas.frames.push(frame);
				offsets.set(animPath, offsetIdx);
			}
		}

		cacheOffsets.set(assetPath, offsets);
		return offsets;
	}

	private function loadAnimateFilePaths(props:ObjectData, path:String):Void {
		var animateFrames = cast(frames, FlxAnimateFrames);
		var merged = new Map<String, Bool>();

		for (anim in props.anims) {
			var animPath = getAnimFilePath(anim);
			if (animPath == null || animPath == props.path || merged.exists(animPath))
				continue;
			merged.set(animPath, true);

			var extra = Paths.getAnimated(joinPath(path, animPath));
			if (extra == null || !(extra is FlxAtlasFrames))
				continue;

			animateFrames.addAtlas(cast extra);
		}
	}

	static function getAnimFilePath(anim:AnimData):Null<String> {
		if (anim.filePath == null)
			return null;
		return (anim.filePath is String) ? cast anim.filePath : (cast anim.filePath : Array<Dynamic>)[0];
	}

	static function getAnimFrameScale(anims:Array<AnimData>, fp:String):Null<Array<Int>> {
		for (anim in anims)
			if (anim.frameScale != null && getAnimFilePath(anim) == fp)
				return anim.frameScale;
		return null;
	}

	public function makeSolidColor(width:Int, height:Int, color:FlxColor = FlxColor.WHITE):FunkinSprite {
		makeGraphic(1, 1, color);
		scale.set(width, height);
		updateHitbox();
		return this;
	}

	public function loadSolidGraphic(props:ObjectData):FunkinSprite {
		var color:FlxColor = props.color != null ? (FlxColor.fromString(props.color) ?? FlxColor.WHITE) : FlxColor.WHITE;
		var w = props.scale != null ? Std.int(props.scale[0]) : 1;
		var h = props.scale != null ? Std.int(props.scale[1]) : 1;
		makeSolidColor(w, h, color);
		loadParams(props);
		updateHitbox();
		assetLoaded = true;
		return this;
	}

	public function loadParams(props:ObjectData):Void {
		if (props.position != null)
			setPosition(x + props.position[0], y + props.position[1]);
		if (props.blend != null)
			blend = @:privateAccess BlendMode.fromString(props.blend);
		if (props.shader != null) {
			var sh = CustomShader.loadShader(props.shader);
			if (sh != null)
				shader = sh;
		}
		if (props.alpha != null)
			alpha = props.alpha;
		if (props.visible != null)
			visible = props.visible;
		if (props.angle != null)
			angle = props.angle;
		if (props.flipX != null) {
			flipX = props.flipX;
			baseFlipX = flipX;
		}
		if (props.flipY != null) {
			flipY = props.flipY;
			baseFlipY = flipY;
		}

		if (props.antialiasing != null) {
			if (props.antialiasing)
				antialiasing = SaveData.data.antialiasing;
			else
				antialiasing = false;
		}

		if (props.scrollFactor != null)
			scrollFactor.set(props.scrollFactor[0], props.scrollFactor[1]);
	}

	public function playAnim(name:Null<String>, ?force:Bool = true) {
		var fullName = name + (suffixes.get(name) ?? '');
		if (!existsAnim(fullName)) {
			if (!missingAnims.contains(fullName)) {
				Console.log('$name Anim Not Existed!', true);
				missingAnims.push(fullName);
			}
			return;
		}
		currentAnim = fullName;
		animation.play(fullName, force);
		activeOffsets(getAnimOffset());

		applyingAnimFlip = true;
		var flip = animFlips.get(fullName);
		if (flip != null) {
			flipX = baseFlipX != flip.x;
			flipY = baseFlipY != flip.y;
		} else {
			flipX = baseFlipX;
			flipY = baseFlipY;
		}
		applyingAnimFlip = false;
	}

	override function set_flipX(value:Bool):Bool {
		if (!applyingAnimFlip)
			baseFlipX = value;
		return super.set_flipX(value);
	}

	override function set_flipY(value:Bool):Bool {
		if (!applyingAnimFlip)
			baseFlipY = value;
		return super.set_flipY(value);
	}

	public function getAnimOffset():Null<Point>
		return offsets.get(currentAnim) ?? {x: 0, y: 0};

	public var registeredAnims:Array<String> = [];

	function _registerAnim(name:String) {
		if (!registeredAnims.contains(name))
			registeredAnims.push(name);
	}

	public function existsAnim(name:String):Bool
		return animation.exists(name) || registeredAnims.contains(name);

	public function isFinished(anim:String):Bool {
		var fullName = anim + (suffixes.get(anim) ?? '');
		return animation.curAnim != null && animation.curAnim.name == fullName && animation.curAnim.finished;
	}

	public function activeOffsets(off:Point)
		offset.set(baseOffset.x - off.x, baseOffset.y - off.y);

	override public function draw():Void {
		if (!assetLoaded)
			return;
		if (isAnimate && (timeline == null || timeline.layers == null || timeline.layers.length == 0))
			return;
		super.draw();
	}

	public function dance() {}

	override public function destroy() {
		if (anim != null)
			anim.pause();

		if (isAnimate && (timeline == null || anim == null))
			frames = null;

		super.destroy();

		offsets = null;
		suffixes = null;
		registeredAnims = null;
	}

	public static function clearMissingCaches():Void {
		missingAnims = [];
		missingAssets = [];
	}
}
