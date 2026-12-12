package funkin.util.plugins;

import flixel.FlxBasic;

class VolumePlugin extends FlxBasic {
	public static function initialize():Void {
		for (p in FlxG.plugins.list)
			if (Std.isOfType(p, VolumePlugin))
				return;
		FlxG.plugins.add(new VolumePlugin());
	}
}
