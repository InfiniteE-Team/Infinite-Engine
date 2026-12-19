package core.audio;

import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.sound.filters.FlxFilteredSound;

/**
 * Just a modified `FlxSound`
 */
class SoundFX extends FlxFilteredSound {
	public function new() {
		super();
	}

	public static function randomPitch(soundPath:String, ?minPitch:Float = 0.8, ?maxPitch:Float = 1, ?volume:Float = 1.0, ?varyVolume:Bool = false):Sound {
		var sound = MasterAudio.playSFX(soundPath, volume);
		if (sound != null) {
			sound.pitch = FlxG.random.float(minPitch, maxPitch);
			if (varyVolume)
				sound.volume = volume * FlxG.random.float(0.85, 1.15);
		}
		return sound;
	}
}
