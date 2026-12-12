package core.schema.data.engine;

import modding.scripting.ScriptHandler;

typedef GlobalData = {
	var ?developerMode:Bool;
	var ?noteSkin:String;
	var ?ui:String;
	var ?startState:String;
	var ?skipTrans:Bool;
}

class GlobalConfig {
	public var globalData:GlobalData;
	public var developerMode:Bool = true;
	public var noteSkin:String = 'default';
	public var ui:String = 'default';
	public var startState:String = 'TitleState';
	public var startStateScript:String = null;
	public var skipTrans:Bool = false;

	public function new() {}

	public function configGlobal() {
		globalData = FormatJson.readJson(Paths.getPath('general/global', 'json'));
		if (globalData == null)
			return;

		noteSkin = globalData.noteSkin ?? 'default';
		ui = globalData.ui ?? 'default';
		developerMode = globalData.developerMode ?? true;
		skipTrans = globalData.skipTrans ?? false;

		if (globalData.startState != null && globalData.startState != "") {
			startState = globalData.startState;
		}
	}

	#if HSCRIPT_ALLOWED
	public static var scriptsGlobals:ScriptHandler = new modding.scripting.ScriptHandler(null);

	public function loadScriptsGlobals():Void {
		if (scriptsGlobals != null) {
			scriptsGlobals.call('onDestroy', []);
			scriptsGlobals.destroy();
		}
		scriptsGlobals = new modding.scripting.ScriptHandler(null);
		scriptsGlobals.loadFolder('general');
		scriptsGlobals.executeAll();
		scriptsGlobals.call('onInit', []);
	}
	#end
}
