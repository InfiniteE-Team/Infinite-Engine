package core.schema.data.engine;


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
		globalData = FormatJson.readJson(Paths.json('general/global'));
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
}
