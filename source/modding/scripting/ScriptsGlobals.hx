package modding.scripting;

#if HSCRIPT_ALLOWED
class ScriptsGlobals extends flixel.FlxBasic {
	public static var instance:ScriptsGlobals;

	public function new() {
		super();
		instance = this;
	}

	public static var script:ScriptHandler = new ScriptHandler(null);

	public function loadScript():Void {
		if (script != null) {
			script.call('onDestroy', []);
			script.destroy();
		}
		script = new ScriptHandler(null);
		script.loadFolder('general');
		script.executeAll();
		script.call('onInit', []);
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		script.call('onUpdate', [elapsed]);
	}

	public function onCloseMod():Void {
		script.call('onCloseMod', []);
	}
}
#end
