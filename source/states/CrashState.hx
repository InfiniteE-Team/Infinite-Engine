package states;

import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;

class CrashState extends MusicBeatState {
	var crashLog:String;

	public function new(crashLog:String) {
		super();
		this.crashLog = crashLog;
	}

	override function create():Void {
		FlxG.sound.music?.stop();
		core.system.Memory.clearGlobalCache();

		FlxG.camera.fade(0xFF000000, 0.4, true);
		FlxG.camera.shake(0.012, 0.2);

		final bg = new flixel.FlxSprite(0, 60).loadGraphic(Paths.getPath('menus/InfiniteCrash', 'image'));
		bg.screenCenter();
		bg.alpha = 0;
		FlxTween.tween(bg, {alpha: 1}, 0.5, {ease: FlxEase.quartOut});
		add(bg);

		var title = new FlxText(0, 40, FlxG.width, '-- INFINITE ENGINE CRASHED --');
		title.setFormat(Paths.getPath('Funkin.otf', 'font'), 32, 0xFFFF5555, CENTER);
		title.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
		title.alpha = 0;
		FlxTween.tween(title, {alpha: 1}, 0.4, {ease: FlxEase.quartOut, startDelay: 0.1});
		add(title);

		var log = new FlxText(40, 110, FlxG.width - 80, crashLog);
		log.setFormat(Paths.getPath('Funkin.otf', 'font'), 30, 0xFFDDDDDD, LEFT);
		log.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 1);
		log.alpha = 0;
		FlxTween.tween(log, {alpha: 1}, 0.4, {ease: FlxEase.quartOut, startDelay: 0.2});
		add(log);

		var hint = new FlxText(0, FlxG.height - 60, FlxG.width, 'Press ENTER to restart   -   Press ESC to quit');
		hint.setFormat(Paths.getPath('Funkin.otf', 'font'), 20, 0xFFAAAAAA, CENTER);
		hint.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
		hint.alpha = 0;
		FlxTween.tween(hint, {alpha: 1}, 0.4, {ease: FlxEase.quartOut, startDelay: 0.35});
		add(hint);
	}

	override function update(elapsed:Float):Void {
		if (FlxG.keys.justPressed.ENTER) {
			saveCrashLog();
			FlxG.camera.fade(0xFF000000, 0.3, false, function() {
				#if desktop
				var exePath = Sys.programPath();
				new sys.io.Process(exePath, []);
				#end
				Sys.exit(0);
			});
		}
		if (FlxG.keys.justPressed.ESCAPE)
			Sys.exit(0);
	}

	function saveCrashLog():Void {
		try {
			var folder = './crash/';
			if (!sys.FileSystem.exists(folder))
				sys.FileSystem.createDirectory(folder);
			var date = Date.now().toString().split(' ').join('_').split(':').join('-');
			sys.io.File.saveContent('${folder}crash_${date}.txt', crashLog + '\n\n> Crash Handler by InfiniteTeam');
		} catch (e:Dynamic) {}
	}
}
