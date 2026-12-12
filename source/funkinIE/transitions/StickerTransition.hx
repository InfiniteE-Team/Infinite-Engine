package funkinIE.transitions;

import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import flixel.math.FlxMath;
import core.graphics.sprites.FunkinSprite;
import core.schema.data.transitions.StickerPack;

class StickerTransition extends flixel.FlxBasic {
	static var _instance:StickerTransition;

	public static var timers:FlxTimerManager = new FlxTimerManager();

	public static function instance():StickerTransition {
		if (_instance == null) {
			_instance = new StickerTransition();
			FlxG.plugins.addPlugin(_instance);
		}
		return _instance;
	}

	var pack:StickerPack;
	var transitionSprite:Null<StickerOverlayContainer>;

	var covered:Bool = false;
	var leaving:Bool = false;

	var isPlaying:Bool = false;
	var onCovered:Void->Void;
	var leaveCallback:Void->Void;

	public static var stickerTimings:Map<FlxSprite, Float> = new Map();

	var activeTimers:Array<FlxTimer> = [];
	var safetyTimer:Null<FlxTimer> = null;

	function new() {
		super();
		visible = false;
		active = false;
		transitionSprite = new StickerOverlayContainer();
	}

	public function show(packName:String, ?onCovered:Void->Void):Void {
		if (isPlaying)
			cancel();

		this.pack = new StickerPack(packName);
		this.onCovered = onCovered;
		isPlaying = true;
		covered = false;
		leaving = false;
		visible = true;
		active = true;
		FlxG.signals.postStateSwitch.add(onStateSwitched);

		cancelSafetyTimer();
		safetyTimer = new FlxTimer(timers).start(8.0, function(_:FlxTimer) {
			if (isPlaying)
				leave();
		});

		transitionSprite.insert();
		regenStickers();
	}

	public function leave(?callback:Void->Void):Void {
		if (!isPlaying) {
			if (callback != null)
				callback();
			return;
		}

		if (leaving) {
			if (callback != null) {
				var prev = leaveCallback;
				leaveCallback = function() {
					if (prev != null)
						prev();
					callback();
				};
			}
			return;
		}
		leaving = true;

		leaveCallback = callback;
		cancelAllTimers();

		cancelSafetyTimer();
		safetyTimer = new FlxTimer(timers).start(3.0, function(_:FlxTimer) {
			var cb = leaveCallback;
			leaveCallback = null;
			finish();
			if (cb != null)
				cb();
		});

		if (transitionSprite != null) {
			transitionSprite.degenStickers(pack, function() {
				finish();
				if (leaveCallback != null) {
					var cb = leaveCallback;
					leaveCallback = null;
					cb();
				}
			});
		} else {
			finish();
			if (leaveCallback != null) {
				var cb = leaveCallback;
				leaveCallback = null;
				cb();
			}
		}
	}

	public function cancel():Void {
		if (!isPlaying)
			return;
		var cb = leaveCallback;
		leaveCallback = null;
		finish();
		if (cb != null)
			cb();
	}

	private function regenStickers():Void {
		transitionSprite.clearStickers();
		stickerTimings.clear();
		cancelAllTimers();

		var regularStickers:Array<FlxSprite> = [];

		var xPos:Float = -100;
		var yPos:Float = -100;

		while (yPos <= FlxG.height) {
			var sticker = makeSprite();
			if (sticker == null)
				break;

			sticker.x = xPos;
			sticker.y = yPos;
			sticker.angle = FlxG.random.int(-60, 70);

			xPos += sticker.frameWidth * 0.7;
			regularStickers.push(sticker);
			transitionSprite.addSticker(sticker);

			if (xPos >= FlxG.width) {
				if (yPos > FlxG.height)
					break;
				xPos = -100;
				yPos += FlxG.random.float(130, 200);
			}
		}

		FlxG.random.shuffle(regularStickers);

		var centerSticker = makeSprite();
		if (centerSticker != null) {
			centerSticker.angle = 0;
			centerSticker.updateHitbox();
			centerSticker.x = (FlxG.width - centerSticker.frameWidth) * 0.5;
			centerSticker.y = (FlxG.height - centerSticker.frameHeight) * 0.5;
			transitionSprite.addSticker(centerSticker);
		}

		var allStickers = regularStickers.slice(0);
		if (centerSticker != null)
			allStickers.push(centerSticker);

		var totalN = allStickers.length;

		for (ind in 0...totalN) {
			var sticker = allStickers[ind];
			var timing = FlxMath.remapToRange(ind, 0, totalN, 0, 0.9);
			var isLast = (ind == totalN - 1);

			stickerTimings.set(sticker, timing);

			var t = new FlxTimer(timers);
			activeTimers.push(t);

			t.start(timing, function(_:FlxTimer) {
				if (sticker == null || !sticker.exists)
					return;

				sticker.visible = true;
				playRandomSound();

				var frameDelay = isLast ? 2 : FlxG.random.int(0, 2);
				var frameTime = (1.0 / 24.0) * frameDelay;

				var snapAndCallback = function() {
					if (sticker != null && sticker.exists)
						sticker.updateHitbox();
					if (isLast) {
						covered = true;
						if (onCovered != null) {
							var cb = onCovered;
							onCovered = null;
							cb();
						}
					}
				};

				if (frameTime > 0) {
					var ft = new FlxTimer(timers);
					activeTimers.push(ft);
					ft.start(frameTime, function(_:FlxTimer) snapAndCallback());
				} else {
					snapAndCallback();
				}
			});
		}
	}

	private function makeSprite():Null<FunkinSprite> {
		var id = pack.randomId();
		if (id == null)
			return null;

		var sticker = new FunkinSprite(0, 0, true);
		try {
			sticker.loadGraphic(pack.graphicPath(id));
		} catch (e:Dynamic) {
			sticker.destroy();
			return null;
		}

		var sc = pack.stickerScale();

		sticker.visible = false;
		sticker.scale.set(sc, sc);
		sticker.antialiasing = pack.stickerAntialiasing();
		sticker.updateHitbox();
		sticker.scrollFactor.set(0, 0);
		return sticker;
	}

	function playRandomSound():Void {
		if (pack == null)
			return;
		try {
			FlxG.sound.play(pack.randomClickSound(), FlxG.random.float(0.9, 1.3));
		} catch (_:Dynamic) {}
	}

	private function finish():Void {
		leaving = false;
		covered = false;
		FlxG.signals.postStateSwitch.remove(onStateSwitched);

		isPlaying = false;
		cancelAllTimers();
		cancelSafetyTimer();
		if (transitionSprite != null)
			transitionSprite.clear();
		stickerTimings.clear();
		onCovered = null;
		visible = false;
		active = false;
	}

	function onStateSwitched():Void
		if (isPlaying && covered && !leaving)
			leave();

	private function cancelAllTimers():Void {
		for (t in activeTimers)
			if (t != null && t.active)
				t.cancel();
		activeTimers = [];
	}

	private function cancelSafetyTimer():Void {
		if (safetyTimer != null) {
			if (safetyTimer.active)
				safetyTimer.cancel();
			safetyTimer = null;
		}
	}

	override public function destroy():Void {
		cancelAllTimers();
		cancelSafetyTimer();
		timers.clear();
		if (transitionSprite != null) {
			transitionSprite.clear();
			transitionSprite = null;
		}
		_instance = null;
		super.destroy();
	}
}

@:access(flixel.FlxCamera)
class StickerOverlayContainer extends openfl.display.Sprite {
	public var stickersCamera:flixel.FlxCamera;
	public var grpStickers:FlxTypedGroup<FunkinSprite>;

	private var dissipationTimers:Array<FlxTimer> = [];
	private var onResizeHandler:(Int, Int) -> Void;

	public function new():Void {
		super();
		visible = false;

		stickersCamera = new flixel.FlxCamera();
		stickersCamera.bgColor = 0x00000000;
		addChild(stickersCamera.flashSprite);

		grpStickers = new FlxTypedGroup<FunkinSprite>();
		grpStickers.camera = stickersCamera;

		onResizeHandler = (_, _) -> onResize();
		scrollRect = new openfl.geom.Rectangle();
		onResize();
	}

	public function update(elapsed:Float):Void {
		StickerTransition.timers.update(elapsed);

		stickersCamera.visible = visible;
		if (!visible)
			return;
		grpStickers?.update(elapsed);
		stickersCamera.update(elapsed);
		stickersCamera?.clearDrawStack();
		stickersCamera?.canvas?.graphics.clear();
		grpStickers?.draw();
		stickersCamera.render();
	}

	public function insert():Void {
		FlxG.addChildBelowMouse(this, 9999);
		visible = true;
		onResize();
		FlxG.signals.preUpdate.add(tick);
		FlxG.signals.gameResized.add(onResizeHandler);
	}

	private function tick():Void
		update(FlxG.elapsed);

	public function clear():Void {
		FlxG.signals.preUpdate.remove(tick);
		if (onResizeHandler != null)
			FlxG.signals.gameResized.remove(onResizeHandler);
		FlxG.removeChild(this);
		visible = false;
		clearStickers();
		stickersCamera?.clearDrawStack();
		stickersCamera?.canvas?.graphics.clear();
	}

	public function onResize():Void {
		x = y = 0;
		scaleX = scaleY = 1;
		if (FlxG.camera != null && FlxG.camera._scrollRect != null && FlxG.camera._scrollRect.scrollRect != null) {
			__scrollRect.setTo(0, 0, FlxG.camera._scrollRect.scrollRect.width, FlxG.camera._scrollRect.scrollRect.height);
		} else if (FlxG.width > 0) {
			__scrollRect.setTo(0, 0, FlxG.width, FlxG.height);
		}
		stickersCamera.onResize();
		stickersCamera._scrollRect.scrollRect = scrollRect;
	}

	public function addSticker(s:FunkinSprite):Void
		grpStickers.add(s);

	public function clearStickers():Void {
		cancelDissipation();
		if (grpStickers != null) {
			for (s in grpStickers.members) {
				if (s == null)
					continue;
				FlxTween.cancelTweensOf(s);
				FlxTween.cancelTweensOf(s.scale);
				s.destroy();
			}
			grpStickers.clear();
		}
	}

	public function degenStickers(pack:StickerPack, onComplete:Void->Void):Void {
		cancelDissipation();

		if (grpStickers == null || grpStickers.members.length == 0) {
			if (onComplete != null)
				onComplete();
			return;
		}

		var total = 0;
		for (s in grpStickers.members)
			if (s != null && s.exists)
				total++;
		if (total == 0) {
			if (onComplete != null)
				onComplete();
			return;
		}

		var done = 0;

		for (sticker in grpStickers.members) {
			if (sticker == null || !sticker.exists)
				continue;

			var timing:Float = StickerTransition.stickerTimings.exists(sticker) ? StickerTransition.stickerTimings.get(sticker) : 0.0;

			var t = new FlxTimer(StickerTransition.timers);
			dissipationTimers.push(t);

			var captured = sticker;
			var capturedTotal = total;

			t.start(timing, function(_:FlxTimer) {
				if (captured != null && captured.exists)
					captured.visible = false;

				try {
					FlxG.sound.play(pack.randomClickSound(), FlxG.random.float(0.9, 1.3));
				} catch (_:Dynamic) {}

				done++;
				if (done >= capturedTotal && onComplete != null)
					onComplete();
			});
		}
	}

	private function cancelDissipation():Void {
		for (t in dissipationTimers)
			if (t != null && t.active)
				t.cancel();
		dissipationTimers = [];
	}
}
