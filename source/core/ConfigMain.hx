package core;

import core.config.CursorConfig;
#if HSCRIPT_ALLOWED
import modding.scripting.ImportsGlobals;
import modding.scripting.ScriptsGlobals;
#end

class ConfigMain extends flixel.FlxState {
	var mainState:String = null;

	public static var globalData:GlobalConfig = new GlobalConfig();

	public static var save:SaveData;
	public static var controls:Controls;

	public static var cursor:CursorConfig;

	public function new() {
		super();
	}

	override public function create() {
		SaveData.initSave();

		#if desktop
		DesktopAPI.configWindow();
		#else
		MobileAPI.init();
		#end

		controls = new Controls();

		Controls.init();

		FlxG.mouse.visible = false;

		#if android
		extension.androidtools.Permissions.requestPermissions(['android.permission.MANAGE_EXTERNAL_STORAGE']);
		#end

		#if V_SLICE_SUPPORT
		modding.vslice.format.VSliceFormat.init();
		#end
		core.assets.Library.initPaths();
		core.system.Memory.clearCache();
		core.assets.Library.reloadMods();

		modding.mods.ModData.ModConfig.init();

		globalData.configGlobal();

		if (globalData.developerMode)
			Console.init();

		if (globalData.startState != null)
			mainState = globalData.startState;

		core.api.AppUtil.updateFramerate(SaveData.data.framerate);

		core.config.SaveScore.load();

		// config ui
		ui.Utils.font = Paths.font('Funkin.otf');
		ui.Utils.antialiasing = SaveData.data.antialiasing;

		core.ui.FPSCounter.instance.updateVisibility();

		#if DISCORD_ALLOWED
		var discordId = (modding.mods.ModData.ModConfig.modData?.discord != null
			&& modding.mods.ModData.ModConfig.modData.discord != "") ? modding.mods.ModData.ModConfig.modData.discord : "1534274562496270356";
		core.api.DiscordAPI.initWithId(discordId);
		core.api.DiscordAPI.instance.setPresence({
			state: "In the Menu",
			details: "Infinite Engine",
			largeImageKey: "icon"
		});
		lime.app.Application.current.onExit.add(function(exitCode) {
			core.api.DiscordAPI.instance.shutdown();
		});
		#end

		#if HSCRIPT_ALLOWED
		ImportsGlobals.init();

		if (ScriptsGlobals.instance != null)
			FlxG.plugins.remove(ScriptsGlobals.instance);
		FlxG.plugins.addPlugin(new ScriptsGlobals());

		ScriptsGlobals.instance?.loadScript();
		#end

		if (core.ui.SoundTray.instance != null)
			core.ui.SoundTray.instance.reload();

		cursor = new CursorConfig();
		cursor.loadCursor();

		FlxG.plugins.drawOnTop = true;
		FlxG.plugins.addPlugin(new core.ui.InfoHelpDebug());

		#if HSCRIPT_ALLOWED
		FlxG.plugins.addPlugin(new modding.HotReloadStates());

		modding.mods.ModWatcher.start();

		if (mainState != null) {
			var innerState:() -> MusicBeatState = () -> {
				var cls = Type.resolveClass(mainState);
				if (cls != null)
					return Type.createInstance(cls, []);
				else
					return modding.scripting.types.ScriptClass.load(mainState);
			};
			MusicBeatState.switchState(() -> new funkinIE.transitions.loading.FunkinPreloader(innerState));
		}
		#end
	}
}
