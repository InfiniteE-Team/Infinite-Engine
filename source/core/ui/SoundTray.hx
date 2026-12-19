package core.ui;

import flixel.system.ui.FlxSoundTray;
import openfl.display.Bitmap;
import openfl.utils.Assets;
import flixel.system.FlxAssets.FlxSoundAsset;

/**
 *  Extends the default flixel soundtray, but with some art
 *  and lil polish!
 *
 *  Gets added to the game in Main.hx, right after FlxGame is new'd
 *  since it's a Sprite rather than Flixel related object
 */
class SoundTray extends FlxSoundTray {
	public static var instance:SoundTray;

	var graphicScale:Float = 0.30;
	var lerpYPos:Float = 0;
	var alphaTarget:Float = 0;
	var volumeMaxSound:FlxSoundAsset;
	var trayHeight:Float = 0;

	public function new() {
		// calls super, then removes all children to add our own
		// graphics
		super();
		instance = this;
		removeChildren();

		var bg:Bitmap = new Bitmap(Assets.getBitmapData(Paths.getPath("general/soundtray/volumebox", 'image')));
		bg.scaleX = graphicScale;
		bg.scaleY = graphicScale;
		bg.smoothing = true;
		addChild(bg);

		y = -height;
		visible = false;

		// makes an alpha'd version of all the bars (bar_10.png)
		var backingBar:Bitmap = new Bitmap(Assets.getBitmapData(Paths.getPath("general/soundtray/bars_10", 'image')));
		backingBar.x = 9;
		backingBar.y = 5;
		backingBar.scaleX = graphicScale;
		backingBar.scaleY = graphicScale;
		backingBar.smoothing = true;
		addChild(backingBar);
		backingBar.alpha = 0.4;

		// clear the bars array entirely, it was initialized
		// in the super class
		_bars = [];

		// 1...11 due to how block named the assets,
		// we are trying to get assets bars_1-10
		for (i in 1...11) {
			var bar:Bitmap = new Bitmap(Assets.getBitmapData(Paths.getPath("general/soundtray/bars_" + i, 'image')));
			bar.x = 9;
			bar.y = 5;
			bar.scaleX = graphicScale;
			bar.scaleY = graphicScale;
			bar.smoothing = true;
			addChild(bar);
			_bars.push(bar);
		}

		screenCenter();

		volumeUpSound = Paths.getPath("general/soundtray/Volup", 'sound');
		volumeDownSound = Paths.getPath("general/soundtray/Voldown", 'sound');
		volumeMaxSound = Paths.getPath("general/soundtray/VolMAX", 'sound');

		trayHeight = height;
		y = -trayHeight - 10;

		getVolumePreferences();
	}

	private static inline function smoothLerp(from:Float, to:Float, elapsed:Float, halfLife:Float):Float {
		return to + (from - to) * Math.pow(0.5, elapsed / halfLife);
	}

	override public function update(ms:Float):Void {
		var elapsed:Float = ms / 1000.0;

		// If it has volume, we want to auto-hide after 1 second (1000ms), we simply decrement a timer
		var hasVolume:Bool = (!FlxG.sound.muted && FlxG.sound.volume > 0);

		if (hasVolume) {
			// Animate sound tray thing
			if (_timer > 0) {
				_timer -= elapsed;
				if (_timer <= 0) {
					lerpYPos = -trayHeight - 10;
					alphaTarget = 0;
				}
			} else if (y <= -trayHeight) {
				visible = false;
				active = false;
			}
		} else if (!visible) {
			showTray();
		}

		y = smoothLerp(y, lerpYPos, elapsed, 0.12);
		alpha = smoothLerp(alpha, alphaTarget, elapsed, 0.08);
		screenCenter();
	}

	override function showIncrement():Void {
		moveTrayMakeVisible(true);
		saveVolumePreferences();
		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('onVolumeUp', [FlxG.sound.volume]);
		#end
	}

	override function showDecrement():Void {
		moveTrayMakeVisible(false);
		saveVolumePreferences();
		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('onVolumeDown', [FlxG.sound.volume]);
		#end
	}

	function moveTrayMakeVisible(up:Bool = false):Void {
		showTray();

		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('onVolumeChange', [FlxG.sound.volume, up]);
		#end

		if (!silent) {
			// This is a FlxSoundAsset currently, but there is or was a Flixel PR to change this to a FlxSound or a Sound bject
			var sound:FlxSoundAsset = FlxG.sound.volume == 1 ? volumeMaxSound : (up ? volumeUpSound : volumeDownSound);
			if (sound != null)
				MasterAudio.playSFX(Std.string(sound));
		}
	}

	function showTray():Void {
		_timer = 0.6;
		lerpYPos = trayHeight - 45;
		if (!visible || !active)
			y = -trayHeight - 10;
		visible = true;
		active = true;
		alphaTarget = 1;

		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('onSoundTrayShow', []);
		#end

		updateBars();
	}

	function updateBars():Void {
		var globalVolume:Int = FlxG.sound.muted || FlxG.sound.volume == 0 ? 0 : Math.round(FlxG.sound.volume * 10);

		for (i in 0..._bars.length)
			_bars[i].visible = i < globalVolume;

		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('onUpdateBars', [_bars, globalVolume]);
		#end
	}

	function getVolumePreferences():Void {
		// Fix for retrieving the saved volume setting when starting the game
		#if FLX_SAVE
		if (FlxG.save.isBound) {
			if (FlxG.save.data.volume != null)
				FlxG.sound.volume = FlxG.save.data.volume;
			if (FlxG.save.data.mute != null)
				FlxG.sound.muted = FlxG.save.data.mute;
		}
		#end
	}

	function saveVolumePreferences():Void {
		// Actually save when the volume is changed / modified
		#if FLX_SAVE
		// Save sound preferences
		if (FlxG.save.isBound) {
			FlxG.save.data.mute = FlxG.sound.muted;
			FlxG.save.data.volume = FlxG.sound.volume;
			FlxG.save.flush();
		}
		#end
	}

	// reload for mod support, since the soundtray is a sprite and not a FlxObject, it doesn't get destroyed when switching states
	public function reload():Void {
		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('onSoundTrayReload', []);
		#end
		removeChildren();

		var bg:Bitmap = new Bitmap(openfl.display.BitmapData.fromFile(Paths.getPath("general/soundtray/volumebox", 'image')));
		bg.scaleX = graphicScale;
		bg.scaleY = graphicScale;
		bg.smoothing = true;
		addChild(bg);

		var backingBar:Bitmap = new Bitmap(openfl.display.BitmapData.fromFile(Paths.getPath("general/soundtray/bars_10", 'image')));
		backingBar.x = 9;
		backingBar.y = 5;
		backingBar.scaleX = graphicScale;
		backingBar.scaleY = graphicScale;
		backingBar.smoothing = true;
		backingBar.alpha = 0.4;
		addChild(backingBar);

		_bars = [];
		for (i in 1...11) {
			var bar:Bitmap = new Bitmap(openfl.display.BitmapData.fromFile(Paths.getPath("general/soundtray/bars_" + i, 'image')));
			bar.x = 9;
			bar.y = 5;
			bar.scaleX = graphicScale;
			bar.scaleY = graphicScale;
			bar.smoothing = true;
			addChild(bar);
			_bars.push(bar);
		}

		screenCenter();
		trayHeight = height;
		y = -trayHeight - 10;

		volumeUpSound = Paths.getPath("general/soundtray/Volup", 'sound');
		volumeDownSound = Paths.getPath("general/soundtray/Voldown", 'sound');
		volumeMaxSound = Paths.getPath("general/soundtray/VolMAX", 'sound');

		#if HSCRIPT_ALLOWED
		GlobalConfig.scriptsGlobals.call('postSoundTrayCreate', [bg, backingBar, _bars, graphicScale]);
		#end

		updateBars();
	}
}
