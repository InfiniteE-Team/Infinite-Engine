package modding.scripting;

class GlobalScripts extends flixel.FlxBasic {
	public static var instance:GlobalScripts;

	public function new() {
		super();
		instance = this;
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		GlobalConfig.globalScripts.call('onUpdate', [elapsed]);
	}
}
