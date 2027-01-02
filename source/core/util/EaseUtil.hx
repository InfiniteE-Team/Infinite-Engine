package core.util;

import flixel.tweens.FlxEase;

@:nullSafety
class EaseUtil {
	/**
	 * Returns an ease function that eases via steps.
	 * Useful for "retro" style fades (week 6!)
	 * @param steps how many steps to ease over
	 * @return Float->Float
	 */
	public static inline function stepped(steps:Int):Float->Float {
		return (t:Float) -> return Math.floor(t * steps) / steps;
	}

	public static function resolveEase(name:Null<String>):Float->Float {
		return switch (name ?? 'linear') {
			case 'easeIn': FlxEase.quadIn;
			case 'easeOut': FlxEase.quadOut;
			case 'easeInOut': FlxEase.quadInOut;
			case 'easeOutBack': FlxEase.backOut;
			case 'elasticOut': FlxEase.elasticOut;
			case 'bounceOut': FlxEase.bounceOut;
			case 'sineIn': FlxEase.sineIn;
			case 'sineOut': FlxEase.sineOut;
			case 'sineInOut': FlxEase.sineInOut;
			case "cubeOut": FlxEase.cubeOut;
			case "quartOut": FlxEase.quartOut;
			case "stepped": core.util.EaseUtil.stepped(2);
			default: FlxEase.linear;
		}
	}
}
