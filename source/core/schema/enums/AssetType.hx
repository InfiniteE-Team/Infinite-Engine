package core.schema.enums;

enum abstract AssetType(String) from String to String {
	var DATA = "data";
	var JSON = "json";
	var FONT = "font";
	var IMAGE = "image";
	var SOUND = "sound";
	var MUSIC = "music";
	var VIDEOS = "videos";
	var SONG_AUDIO = "songAudio";
	var ANIMATED = "animated";
	var XML = "xml";
	var SHADERS = "shaders";
	var STATES = "states";
	var SUBSTATES = "substates";
	var TYPEDEFS = "typedefs";
	var SCRIPT = "script";
	var DEFAULT = "default";

	public inline function scriptFolder():String {
		return switch (this) {
			case STATES:
				"source/states";
			case SUBSTATES:
				"source/substates";
			case TYPEDEFS:
				"source/typedefs";
			default:
				"";
		};
	}
}
