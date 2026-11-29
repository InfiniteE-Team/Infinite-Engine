package core.ui;

import core.api.Memory;
import openfl.text.TextFieldAutoSize;
// filters
import openfl.filters.GlowFilter;
import flixel.util.FlxColor;
import openfl.filters.BitmapFilterQuality;

class FPS extends openfl.display.FPS {
	public var peakRAM:Float = 0;
	public var glowColor:FlxColor = FlxColor.fromString('#00ccff');

	public function new(x:Float, y:Float, color:Int) {
		super(x, y, color);
		autoSize = TextFieldAutoSize.LEFT;
		defaultTextFormat = new openfl.text.TextFormat(Paths.getPath("5by7_b.ttf", "font"), 13, color);
		var glow = new openfl.filters.GlowFilter(glowColor, 1.0, 6, 6, 100, BitmapFilterQuality.MEDIUM);
		text = 'FPS: 0\n\nTask MEM: 0.0 MB / 0.0 MB';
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
		infoFPS();
	}

	var mods:String = '';

	public function infoFPS() {
		var currentMem:Float = Memory.getProcessMemoryMB();
		if (currentMem > peakRAM) {
			peakRAM = currentMem;
		}

		var mem:String = Memory.formatRam(currentMem);
		var maxMem:String = Memory.formatRam(peakRAM);
		var gc:String = Memory.formatRam(cpp.vm.Gc.memUsage() / (1024 * 1024));

		if (!core.ConfigMain.globalData.developerMode) {
			text = 'FPS: $currentFPS | GC: $gc\n\nTask: $mem / $maxMem';
		} else {
			if (modding.mods.ModsRegistry.onMod)
				mods = ' - ' + modding.mods.ModsRegistry.currentMod;

			text = 'FPS: $currentFPS | GC: $gc\n\nTask: $mem / $maxMem\n\nDeveloper Mode' + mods;
		}
	}
}
