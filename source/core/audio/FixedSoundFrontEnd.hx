package core.audio;

import core.system.Memory;
import flixel.sound.FlxSound;
import flixel.sound.FlxSoundGroup;

class FixedSoundFrontEnd extends flixel.system.frontEnds.SoundFrontEnd {
	static function resolveToSound(asset:Dynamic):Dynamic {
		if ((asset is String)) {
			var path:String = cast asset;
			if (path != null) {
				if (Paths.exists(path)) {
					try {
						var cached = Memory.getSound(path);
						if (cached != null)
							return cached;
					} catch (e:Dynamic) {
						Console.log("Error loading sound", true);
					}
				}
				if (openfl.utils.Assets.exists(path))
					return openfl.utils.Assets.getSound(path);
			}
		}
		return asset;
	}

	override public function play(asset:flixel.system.FlxAssets.FlxSoundAsset, volume = 1.0, loop = false, ?group:FlxSoundGroup, autoDestroy = true,
			?onComplete:() -> Void):FlxSound {
		return super.play(cast resolveToSound(asset), volume, loop, group, autoDestroy, onComplete);
	}

	override public function load(?asset:flixel.system.FlxAssets.FlxSoundAsset, volume = 1.0, loop = false, ?group:flixel.sound.FlxSoundGroup,
			autoDestroy = false, autoPlay = false, ?url:String, ?onComplete:() -> Void, ?onLoad:() -> Void):flixel.sound.FlxSound {
		return super.load(cast resolveToSound(asset), volume, loop, group, autoDestroy, autoPlay, url, onComplete, onLoad);
	}
}
