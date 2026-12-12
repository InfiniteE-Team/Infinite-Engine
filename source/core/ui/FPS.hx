package core.ui;

import core.util.MemoryUtil;
import openfl.text.TextFormat;
import openfl.text.TextFieldAutoSize;
// filters
import flixel.util.FlxColor;
import openfl.filters.GlowFilter;
import openfl.filters.BitmapFilterQuality;

class FPS extends openfl.display.FPS {
	public var peakRAM:Float = 0;
	public var glowColor:FlxColor = FlxColor.fromString('#00ccff');

	public function new(x:Float, y:Float, color:Int) {
		super(x, y, color);
		autoSize = TextFieldAutoSize.LEFT;
		defaultTextFormat = new TextFormat(Paths.getPath("5by7_b.ttf", "font"), 13, color);
		var glow = new GlowFilter(glowColor, 1.0, 6, 6, 100, BitmapFilterQuality.MEDIUM);
		if (MemoryUtil.IMPLEMENTED_TASK)
			text = 'FPS: 0 | GC: 0.0B\n\nTask: 0.0B / 0.0B';
		else
			text = 'FPS: 0 | GC: 0.0B\n\nTask: NOT IMPLEMENTED';
		filters = [glow];
	}

	@:noCompletion
	var sinceRefresh:Float = 0;

	// the glow filter redraws on every text change, so it only refreshes twice a second -JloorDev
	override private function __enterFrame(e:Float):Void {
		currentTime += e;

		times.push(currentTime);
		while (times[0] < currentTime - 1000)
			times.shift();
		currentFPS = times.length;

		sinceRefresh += e;
		if (sinceRefresh < 500)
			return;
		sinceRefresh = 0;

		getInfoFPS();
	}

	public function getInfoFPS() {
		var currentMem:Float = MemoryUtil.getTaskMemory();
		if (currentMem > peakRAM)
			peakRAM = currentMem;

		var format = flixel.util.FlxStringUtil.formatBytes;
		var task = MemoryUtil.IMPLEMENTED_TASK ? '${format(currentMem)} / ${format(peakRAM)}' : 'NOT IMPLEMENTED';

		text = 'FPS: $currentFPS | GC: ${format(MemoryUtil.getGCMemory())}\n\nTask: $task';

		if (core.ConfigMain.globalData?.developerMode == true) {
			var mod = modding.mods.ModsRegistry;
			text += '\n\nDeveloper Mode' + (mod.onMod ? ' - ' + mod.currentMod : '');
		}
	}
}
