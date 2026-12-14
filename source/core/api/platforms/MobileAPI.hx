package core.api.platforms;

import openfl.display.StageQuality;

class MobileAPI {
	public static function init()
		FlxG.stage.quality = StageQuality.MEDIUM;
}
