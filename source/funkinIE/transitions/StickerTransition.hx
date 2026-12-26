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
	var overlay:Null<StickerOverlayContainer>;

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
		overlay = new StickerOverlayContainer();
	}

	public function show(packName:String, ?onCovered:Void->Void):Void {
		if (isPlaying)
			cancel();

		pack = new StickerPack(packName);
		this.onCovered = onCovered;
		isPlaying = true;
		covered = false;
		leaving = false;
		visible = true;
		active = true;

		FlxG.signals.postStateSwitch.add(onStateSwitched);
		armSafetyTimer(8.0, () -> if (isPlaying) leave());

		overlay.insert();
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
				leaveCallback = () -> {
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
		armSafetyTimer(3.0, finishAndCallLeave);

		if (overlay != null)
			overlay.degenStickers(pack, finishAndCallLeave);
		else
			finishAndCallLeave();
	}

	public function cancel():Void {
		if (!isPlaying)
			return;
		finishAndCallLeave();
	}

	private function regenStickers():Void {
		overlay.clearStickers();
		stickerTimings.clear();
		cancelAllTimers();

		var stickers:Array<FlxSprite> = [];
		var xPos:Float = -100;
		var yPos:Float = -100;

		while (xPos <= FlxG.width) {
			var s = makeSprite();
			if (s == null)
				break;

			s.x = xPos;
			s.y = yPos;
			s.angle = FlxG.random.int(-60, 70);
			stickers.push(s);
			overlay.addSticker(s);

			xPos += s.frameWidth * 0.7;
			if (xPos >= FlxG.width && yPos <= FlxG.height) {
				xPos = -100;
				yPos += FlxG.random.float(70, 150);
			}
		}

		FlxG.random.shuffle(stickers);

		var center = makeSprite();
		if (center != null) {
			center.angle = 0;
			center.updateHitbox();
			center.screenCenter();
			overlay.addSticker(center);
			stickers.push(center);
		}

		var total = stickers.length;
		var baseScale = pack != null ? pack.stickerScale() : 1.0;

		for (i in 0...total) {
			var sticker = stickers[i];
			var isLast = (i == total - 1);
			var timing = FlxMath.remapToRange(i, 0, total, 0, 0.9);
			stickerTimings.set(sticker, timing);

			startTimer(timing, () -> {
				if (sticker == null || !sticker.exists)
					return;

				sticker.visible = true;
				playClickSound();

				var frameDelay = isLast ? 2 : FlxG.random.int(0, 2);
				startTimer((1.0 / 24.0) * frameDelay, () -> {
					if (sticker != null && sticker.exists) {
						var pop = FlxG.random.float(0.97, 1.02);
						sticker.scale.set(baseScale * pop, baseScale * pop);
					}
					if (isLast) {
						covered = true;
						var cb = onCovered;
						onCovered = null;
						if (cb != null)
							cb();
					}
				});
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
		} catch (_:Dynamic) {
			sticker.destroy();
			return null;
		}

		var sc = pack.stickerScale();
		sticker.visible = false;
		sticker.scale.set(sc, sc);
		sticker.antialiasing = pack.stickerAntialiasing();
		sticker.scrollFactor.set(0, 0);
		return sticker;
	}

	function playClickSound():Void {
		if (pack == null)
			return;
		try {
			MasterAudio.playSFX(pack.randomClickSound(), FlxG.random.float(0.9, 1.3));
		} catch (_:Dynamic) {}
	}

	function onStateSwitched():Void {
		if (!isPlaying)
			return;

		onCovered = null;
		leaving = false;
		leave(leaveCallback);
	}

	private function startTimer(seconds:Float, cb:Void->Void):Void {
		var t = new FlxTimer(timers);
		activeTimers.push(t);
		t.start(seconds, _ -> cb());
	}

	private function armSafetyTimer(seconds:Float, cb:Void->Void):Void {
		cancelSafetyTimer();
		safetyTimer = new FlxTimer(timers).start(seconds, _ -> cb());
	}

	private function finishAndCallLeave():Void {
		var cb = leaveCallback;
		leaveCallback = null;
		finish();
		if (cb != null)
			cb();
	}

	private function finish():Void {
		leaving = false;
		covered = false;
		isPlaying = false;
		onCovered = null;

		FlxG.signals.postStateSwitch.remove(onStateSwitched);
		cancelAllTimers();
		cancelSafetyTimer();
		stickerTimings.clear();

		if (overlay != null)
			overlay.clear();

		visible = false;
		active = false;
	}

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
		if (overlay != null) {
			overlay.clear();
			overlay = null;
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
		if (FlxG.camera?._scrollRect?.scrollRect != null) {
			var r = FlxG.camera._scrollRect.scrollRect;
			__scrollRect.setTo(0, 0, r.width, r.height);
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
		if (grpStickers == null)
			return;
		for (s in grpStickers.members) {
			if (s == null)
				continue;
			FlxTween.cancelTweensOf(s);
			FlxTween.cancelTweensOf(s.scale);
			s.destroy();
		}
		grpStickers.clear();
	}

	public function degenStickers(pack:StickerPack, onComplete:Void->Void):Void {
		cancelDissipation();

		var activeStickers = [for (s in grpStickers.members) if (s != null && s.exists) s];
		if (activeStickers.length == 0) {
			if (onComplete != null)
				onComplete();
			return;
		}

		var done = 0;
		var total = activeStickers.length;

		for (sticker in activeStickers) {
			var timing = StickerTransition.stickerTimings.exists(sticker) ? StickerTransition.stickerTimings.get(sticker) : 0.0;
			var t = new FlxTimer(StickerTransition.timers);
			dissipationTimers.push(t);

			t.start(timing, _ -> {
				if (sticker != null && sticker.exists)
					sticker.visible = false;
				try {
					MasterAudio.playSFX(pack.randomClickSound(), FlxG.random.float(0.9, 1.3));
				} catch (_:Dynamic) {}

				if (++done >= total && onComplete != null)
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
