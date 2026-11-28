package core.system.warnings;

class TroubleShooter {
	public function new() {}

	public function launchCrash(errorMessage:String) {
		Sys.println(errorMessage);

		if (FlxG.game != null) {
			try {
				if (FlxG.state != null && FlxG.state.subState != null)
					FlxG.state.closeSubState();
				FlxG.switchState(() -> new states.CrashState(errorMessage));
				return;
			} catch (e:Dynamic) {}
		}

		var folder = './crash/';
		try {
			if (!sys.FileSystem.exists(folder))
				sys.FileSystem.createDirectory(folder);
			var date = Date.now().toString().split(' ').join('_').split(':').join('-');
			sys.io.File.saveContent('${folder}crash_${date}.txt', errorMessage + '\n\n> Crash Handler by InfiniteTeam');
		} catch (_:Dynamic) {}

		if (lime.app.Application.current?.window != null)
			lime.app.Application.current.window.alert(errorMessage, 'Infinite Engine - Crash!');

		Sys.exit(1);
	}
}
