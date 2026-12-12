package modding.scripting;

class ScriptsGlobals extends flixel.FlxBasic {
	public static var instance:ScriptsGlobals;

	public function new() {
		super();
		instance = this;
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		GlobalConfig.scriptsGlobals.call('onUpdate', [elapsed]);
	}
}
