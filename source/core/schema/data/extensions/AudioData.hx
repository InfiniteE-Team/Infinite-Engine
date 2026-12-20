package core.schema.data.extensions;

import flixel.sound.FlxSound;

typedef AudioData = {
	var name:String;
	var path:String;
	var ?volume:Float; // 0.0 – 1.0
	var ?bpm:Float;
	var ?looped:Bool;
	var ?fadeIn:Float;
	var ?fadeOut:Float;
	var ?startTime:Float;
	var ?event:String; // "start" | "hover" | "click" | "destroy"
	var ?pitch:Float;
	var ?channel:String; // "music" | "sfx" | "voice" | "ambient"
}

class AudioConfig {
	public function new() {}

	public static function playElementAudio(audio:AudioData, ?folder:String = ''):FlxSound {
		if (audio == null)
			return null;

		var path = audio.channel == 'music' ? Paths.music(folder + audio.path) : Paths.sound(folder + audio.path);
		if (path == null) {
			trace('AudioConfig: path not found for ${audio.path}');
			return null;
		}

		var isMusic = audio.channel == 'music' || audio.looped == true;
		if (isMusic) {
			MasterAudio.playMusic(path, audio.volume ?? 1.0, audio.looped ?? true);
			if (audio.fadeIn != null)
				FlxG.sound.music.fadeIn(audio.fadeIn, 0, audio.volume ?? 1.0);
			return FlxG.sound.music;
		} else {
			var sfx = MasterAudio.playSFX(path, audio.volume ?? 1.0);
			if (sfx != null && audio.pitch != null)
				sfx.pitch = audio.pitch;
			return sfx;
		}
	}

	public function loadNameVars(data:AudioData) {
		var name = data.name;
	}
}
