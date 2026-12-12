package funkin.util;

import flixel.tweens.FlxTween;

class FlxTweenUtil {
	public static function pauseTweensOf(object:Dynamic, ?fieldPaths:Array<String>):Void
		@:privateAccess FlxTween.globalManager.forEachTweensOf(object, fieldPaths, t -> t.active = false);

	public static function resumeTweensOf(object:Dynamic, ?fieldPaths:Array<String>):Void
		@:privateAccess FlxTween.globalManager.forEachTweensOf(object, fieldPaths, t -> t.active = true);
}
