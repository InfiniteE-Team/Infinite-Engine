package core.ui;

import core.ConfigMain;
import flixel.FlxBasic;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import core.rhythm.RhythmTracker;

class InfoHelpDebug extends FlxBasic {
	public static var instance:InfoHelpDebug;

	public var label:FlxText;
	public var tracker:Null<RhythmTracker>;

	var open:Bool = false;
	var closedY:Float;
	var openY:Float;

	public function new(x:Float = 10, y:Float = 10, ?fieldWidth:Float = 0) {
		super();
		instance = this;

		closedY = y - 30;
		openY = y;

		label = new FlxText(x, closedY, fieldWidth, "Beats: 0 - Steps: 0", 18);
		label.autoSize = true;
		label.scrollFactor.set(0, 0);
		label.setBorderStyle(OUTLINE, 0xFF000000, 1.5);
		label.x = FlxG.height - label.width - x;
		applyTopCamera();
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);

		setBeatStep();

		if (ConfigMain.globalData != null && ConfigMain.globalData.developerMode) {
			if (FlxG.keys.justPressed.F4)
				openUI();
		}

		if (label != null && open)
			label.update(elapsed);
	}

	override public function draw():Void {
		super.draw();
		if (label != null && open)
			label.draw();
	}

	public function setBeatStep():Void {
		if (label == null)
			return;

		if (tracker != null)
			label.text = 'Beats: ' + tracker.beat + ' - Steps: ' + tracker.step;
		else
			label.text = 'Beats: 0 - Steps: 0';
	}

	public function openUI():Void {
		open = !open;
		var targetY = open ? openY : closedY;
		FlxTween.cancelTweensOf(label);
		FlxTween.tween(label, {y: targetY}, 0.2);
	}

	function applyTopCamera():Void {
		if (FlxG.cameras.list.length > 0) {
			var topCam = FlxG.cameras.list[FlxG.cameras.list.length - 1];
			if (label.cameras == null || label.cameras[0] != topCam)
				label.cameras = [topCam];
		}
	}

	override public function destroy():Void {
		if (label != null) {
			FlxTween.cancelTweensOf(label);
			label.destroy();
			label = null;
		}
		if (instance == this)
			instance = null;
		super.destroy();
	}
}
