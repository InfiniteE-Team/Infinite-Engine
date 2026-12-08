package funkinIE.game.objects;

import funkin.vis.dsp.SpectralAnalyzer;
import flixel.sound.FlxSound;
import flixel.util.FlxColor;

class AudioVisualizer extends flixel.FlxSprite {
	var analyzer:SpectralAnalyzer;
	var bars:Array<flixel.FlxSprite> = [];

	public var barCount:Int = 32;
	public var barWidth:Float = 10;
	public var barGap:Float = 4;
	public var maxBarHeight:Float = 150;
	public var barColor:FlxColor = FlxColor.WHITE;

	public function new(x:Float, y:Float, sound:FlxSound, ?bars:Int = 32) {
		super(x, y);
		this.barCount = bars;
		makeGraphic(1, 1, FlxColor.TRANSPARENT);
		@:privateAccess
		var src = sound._sound.__audioSource;
		if (src != null) {
			analyzer = new SpectralAnalyzer(src, barCount);
			analyzer.minDb = -70;
			analyzer.maxDb = -20;
		}
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		if (analyzer == null)
			return;
		var levels = analyzer.getLevels();
		for (i in 0...bars.length) {
			if (i >= levels.length)
				break;
			bars[i].scale.y = levels[i].value;
			bars[i].updateHitbox();
		}
	}

	public function buildBars(?parent:flixel.group.FlxGroup):Void {
		for (i in 0...barCount) {
			var bar = new flixel.FlxSprite(x + i * (barWidth + barGap), y);
			bar.makeGraphic(Std.int(barWidth), Std.int(maxBarHeight), barColor);
			bar.scale.y = 0;
			bar.updateHitbox();
			bars.push(bar);
			if (parent != null)
				parent.add(bar);
		}
	}
}
