package core.api.platforms;

#if windows
import winapi.WindowsAPI;
#end
import openfl.Lib;
import sys.io.Process;
import flash.system.System;
import openfl.display.StageQuality;

#if desktop
class DesktopAPI {
	public static final commandKey:String = #if !mac 'Ctrl'; #else 'Cmd'; #end
	public static var ctrl(get, never):Bool;

	static inline function get_ctrl():Bool {
		if (FlxG.keys == null)
			return false;
		#if mac
		return FlxG.keys.pressed.COMMAND;
		#else
		return FlxG.keys.pressed.CONTROL;
		#end
	}

	public static function init() {
		#if windows
		WindowsAPI.reDefineMainWindowTitle(lime.app.Application.current.window.title);
		WindowsAPI.setWindowRound(WindowRound.DWMWCP_ROUND);
		WindowsAPI.windowDarkMode(true);
		#end
		scaleWindow();
	}

	public static function scaleWindow() {
		#if windows
		WindowsAPI.setProgramDPIAware();
		#end
		Lib.application.window.x = Std.int((Lib.application.window.display.bounds.width - Lib.application.window.width) / 2);
		Lib.application.window.y = Std.int((Lib.application.window.display.bounds.height - Lib.application.window.height) / 2);
	}

	public static function setFullscreen(value:Bool) {
		openfl.Lib.application.window.fullscreen = value;
		core.api.AppUtil.resizeGame();
	}

	public static function setBorderless(value:Bool) {
		openfl.Lib.application.window.borderless = value;
	}

	public static function setAutoPause(value:Bool) {
		FlxG.autoPause = value;
	}

	public static function configWindow() {
		switch (SaveData.data.windowmode) {
			case 'Fullscreen':
				DesktopAPI.setFullscreen(true);
				DesktopAPI.setBorderless(false);
			case 'Windowed':
				DesktopAPI.setFullscreen(false);
				DesktopAPI.setBorderless(false);
			case 'Borderless':
				DesktopAPI.setFullscreen(false);
				DesktopAPI.setBorderless(true);
		}
		FlxG.stage.quality = StageQuality.HIGH;
	}
}
#else
class DesktopAPI {
	public static final commandKey:String = #if mac 'Cmd'; #else 'Ctrl'; #end

	public static function init() {}

	public static function scaleWindow() {}

	public static function setFullscreen(value:Bool) {}

	public static function setBorderless(value:Bool) {}

	public static function setAutoPause(value:Bool) {}

	public static function configWindow() {}
}
#end
