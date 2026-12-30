package modding.scripting;

import hxscript.Config;
import hxscript.setup.Boot;
import hxscript.setup.Shims;
import modding.scripting.interp.*;
import funkinIE.game.modchart.modifiers.Modifiers;

class ImportsGlobals {
	static var initialized:Bool = false;

	public static var hxClassPaths:Array<String> = [
		// Flixel
		'flixel.FlxG',
		'flixel.FlxSprite',
		'flixel.text.FlxText',
		'flixel.sound.FlxSound',
		'flixel.tweens.FlxTween',
		'flixel.util.FlxTimer',
		'flixel.tweens.FlxEase',
		'flixel.math.FlxMath',
		// Engine
		'core.schema.data.engine.GlobalData.GlobalConfig',
		'funkinIE.game.objects.Bar',
		'funkinIE.game.PlayState',
		'funkinIE.menus.objects.Alphabet',
		'funkinIE.game.objects.sprites.Character',
		'funkinIE.game.objects.sprites.Stage',
		'core.assets.Paths',
		'core.graphics.sprites.FunkinSprite',
		'core.rhythm.RhythmCore',
		'modding.scripting.ScriptHandler',
		// input
		'core.input.Controls',
		#if FORCE_TOUCH
		'core.input.TouchInput',
		#end
		'states.MusicBeatState',
		// Audio
		'core.audio.Sound',
		'core.audio.SoundFX',
		'core.audio.MasterAudio',
		'funkinIE.game.audio.SongAudio',
		// Cutscenes
		'funkinIE.cutscenes.VideoState',
		'funkinIE.game.objects.cutscenes.VideoSprite',
		// Scripting
		'modding.scripting.interfaces.ScriptState',
		'modding.scripting.interfaces.ScriptSubstate',
		'modding.scripting.types.ScriptClass',
		'funkinIE.game.Song',
		// Shaders
		'core.graphics.shaders.CustomShader',
		// Modchart
		'funkinIE.game.modchart.ModchartSystem',
		// Foxlite
		'foxlite.FoxBasic',
		'foxlite.FoxCache',
		'foxlite.FoxCamera',
		'foxlite.FoxInstancedModel',
		'foxlite.FoxLayer',
		'foxlite.FoxModel',
		'foxlite.FoxObject',
		'foxlite.FoxOfflineScene',
		'foxlite.FoxScene',
		'foxlite.FoxShader',
	];

	public static function init():Void {
		if (initialized)
			return;
		initialized = true;

		#if HSCRIPT_ALLOWED
		Config.interpClass = GameInterp;
		Boot.importGlobals(hxClassPaths);
		registerValues((k, v) -> Config.globalVariables.set(k, v));

		ScriptModule.globalEnv.scriptFolders = [core.assets.Library.baseFolder];

		Shims.register();

		#if hxscript_cppia
		hxscript.compile.Compiler.ambient = hxClassPaths;
		#end
		#end
	}

	static function registerValues(set:String->Dynamic->Void):Void {
		// Config Windows
		#if windows
		set('WindowsAPI', winapi.WindowsAPI);
		set('WindowsGDI', winapi.gdi.WindowsGDI);
		#end

		// Flixel
		set("FlxG", flixel.FlxG);
		set("FlxSprite", flixel.FlxSprite);
		set("FlxText", flixel.text.FlxText);
		set("FlxSound", flixel.sound.FlxSound);
		set("FlxTween", flixel.tweens.FlxTween);
		set("FlxTimer", flixel.util.FlxTimer);
		set("FlxEase", flixel.tweens.FlxEase);
		set("FlxMath", flixel.math.FlxMath);
		// Engine
		set("Camera", core.graphics.Camera);
		set("Paths", core.assets.Paths);
		set("FunkinSprite", core.graphics.sprites.FunkinSprite);
		set("Controls", Controls);
		set("MusicBeatState", states.MusicBeatState);
		set("StoryMenuState", funkinIE.menus.StoryMenuState);
		set("SaveData", SaveData);
		set("MasterAudio", core.audio.MasterAudio);
		set("ScriptState", modding.scripting.interfaces.ScriptState);
		set("ScriptSubstate", modding.scripting.interfaces.ScriptSubstate);
		set("Console", Console);
		set("Alphabet", funkinIE.menus.objects.Alphabet);
		// Cutscenes
		set("VideoState", funkinIE.cutscenes.VideoState);
		// Render
		set("CustomShader", core.graphics.shaders.CustomShader);
		// Config global
		set("globalConfig", core.ConfigMain.globalData);
		set("modData", modding.mods.ModData.ModConfig.modData);

		// Modifiers
		set("XModifier", XModifier);
		set("YDModifier", YDModifier);
		set("InvertSineModifier", InvertSineModifier);
		set("IncomingAngleModifier", IncomingAngleModifier);
		set("StrumLineRotateModifier", StrumLineRotateModifier);
		set("NoteAngleModifier", NoteAngleModifier);
		set("WaveXModifier", WaveXModifier);
		set("WaveYModifier", WaveYModifier);
		set("SpiralModifier", SpiralModifier);
		set("BounceModifier", BounceModifier);
		set("ShrinkModifier", ShrinkModifier);
		set("AlphaModifier", AlphaModifier);
		set("DrunkModifier", DrunkModifier);
		set("TornadoModifier", TornadoModifier);
		set("TipsyModifier", TipsyModifier);
		set("TipsyZModifier", TipsyZModifier);
		set("ReverseModifier", ReverseModifier);
		set("FlipModifier", FlipModifier);
		set("ConfusionModifier", ConfusionModifier);
		set("MiniModifier", MiniModifier);
		set("StealthModifier", StealthModifier);
		set("ZModifier", ZModifier);
		set("SpeedModifier", SpeedModifier);
		set("ConfusionOffsetModifier", ConfusionOffsetModifier);
		set("TwirlModifier", TwirlModifier);
		set("ShakyModifier", ShakyModifier);
		set("PulseModifier", PulseModifier);
		set("BlinkModifier", BlinkModifier);
		set("TanDrunkModifier", TanDrunkModifier);
		set("BeatXModifier", BeatXModifier);
		set("ShrinkXModifier", ShrinkXModifier);
	}
}
