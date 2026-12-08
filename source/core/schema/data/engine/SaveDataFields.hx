package core.schema.data.engine;

typedef SaveDataFields = {
	// visual
	var ?framerate:Int;
	var ?windowmode:String;
	var ?fpsVisible:Bool;
	var ?antialiasing:Bool;
	var ?shaders:Bool;

	/**
	 * If disabled, flashing lights in the main menu and other areas will be less intense.
	 * @default `true`
	 */
	var ?flashingLights:Bool;
	var ?autoPause:Bool;

	// gameplay
	var ?downscroll:Bool;
	var ?middlescroll:Bool;
	var ?ghosttaping:Bool;
	var ?laneBackdrop:Float;
	var ?botplay:Bool;
	var ?cameraMovement:Bool;

	var ?comboPosX:Float;
	var ?comboPosY:Float;

	// controls
	var ?noteKeyPresets:haxe.DynamicAccess<Array<Array<String>>>;
	var ?uiKeys:Array<Array<String>>;

	// debug
	var logInScreen:Null<Bool>;

	// mods
	var onMod:Null<Bool>;
	var currentMod:Null<String>;
}
