package funkinIE.game;

import core.audio.Sound;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import states.substates.BlurSubstate;

class PauseMenuSubstate extends BlurSubstate {
	var bg:FlxSprite;

	var text:FlxText;

	public var pauseMenuMusic:Sound;

	var options:Array<String> = ['Resume', 'Restart Song', 'Change Difficulty', 'Options', 'Exit to Menu'];
	var defaultOptions:Array<String> = ['Resume', 'Restart Song', 'Change Difficulty', 'Options', 'Exit to Menu'];
	var optionsCutscene:Array<String> = ['Resume', 'Skip Cutscene', 'Options', 'Exit to Menu'];

	var tips:Array<String> = [
		"Stay calm, the rhythm flows better without stress.",
		"Beep, bop, skdoo bep!",
		"Practice makes perfect (and avoids frustration).",
		"Are you sure you don't need a break?",
		"Follow the rhythm, not just the keys."
	];

	var curSelect:Int = 0;

	var texts:Array<FlxText> = [];

	var infoSongs:Array<FlxText> = [];

	var nameSong:FlxText;
	var difficulty:FlxText;
	var blueBalled:FlxText;

	var modeDifficultyChanging:Bool = false;

	public function new() {
		super(2.0);
	}

	override public function create() {
		super.create();

		#if HSCRIPT_ALLOWED
		initScript();
		script.executeAll();
		script.call("onCreate", []);
		#end

		if (PlayState.instance.isInCutscene)
			options = optionsCutscene;

		pauseMenuMusic = new Sound(MUSIC, Paths.getPath('menus/pause/pauseInfinite', "music"), false);
		pauseMenuMusic.baseVolume = 0.5;
		pauseMenuMusic.onLoaded = () -> {
			pauseMenuMusic.looped = true;
			pauseMenuMusic.play();
		};
		pauseMenuMusic.looped = true;
		pauseMenuMusic.loadFromPath(Paths.getPath('menus/pause/pauseInfinite', "music"));
		FlxG.sound.list.add(pauseMenuMusic);

		bg = new FlxSprite().makeGraphic(1280, 720, FlxColor.BLACK);
		bg.antialiasing = SaveData.data.antialiasing;
		bg.alpha = 0.6;
		bg.scrollFactor.set(0, 0);
		bg.screenCenter();
		add(bg);

		for (i in 0...options.length) {
			text = new FlxText(100, 100 + (i * 60), FlxG.width, options[i]);
			text.setFormat(Paths.getPath('Funkin.otf', 'font'), 34, 0xFFFFFFFF, "left");
			text.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
			text.antialiasing = SaveData.data.antialiasing;
			text.scrollFactor.set(0, 0);
			texts.push(text);
			add(text);
		}

		var textInfo:Array<String> = [
			PlayState.instance.curSong,
			'Difficulty: ${core.rhythm.DiffsUtils.difficulties[PlayState.instance.curDifficulty].toUpperCase()}',
			'Blue Balled: ${PlayStateConfig.blueBalled}'
		];

		for (i in 0...textInfo.length) {
			var infoSong = new FlxText(0, 0 + (i * 38), FlxG.width - 20, textInfo[i]);
			infoSong.setFormat(Paths.getPath('Funkin.otf', 'font'), 32, 0xFFFFFFFF, "right");
			infoSong.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
			infoSong.antialiasing = SaveData.data.antialiasing;
			infoSong.scrollFactor.set(0, 0);
			infoSong.alpha = 0;
			infoSongs.push(infoSong);
			add(infoSong);
		}

		nameSong = infoSongs[0];
		difficulty = infoSongs[1];
		blueBalled = infoSongs[2];

		FlxTween.tween(nameSong, {alpha: 1, y: nameSong.y + 20}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(difficulty, {alpha: 1, y: difficulty.y + 20}, 0.7, {ease: FlxEase.circOut});
		FlxTween.tween(blueBalled, {alpha: 1, y: blueBalled.y + 20}, 0.9, {ease: FlxEase.circOut});

		var tipText = new FlxText(0, 0, FlxG.width, tips[Std.random(tips.length)]);
		tipText.setFormat(Paths.getPath('Funkin.otf', 'font'), 24, 0xFFFFFFFF, "center");
		tipText.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
		tipText.antialiasing = SaveData.data.antialiasing;
		tipText.alpha = 0;
		tipText.scrollFactor.set(0, 0);
		tipText.y = FlxG.height - tipText.height - 40;
		add(tipText);

		FlxTween.tween(tipText, {alpha: 1, y: tipText.y + 20}, 1.2, {ease: FlxEase.circOut});

		#if HSCRIPT_ALLOWED
		script.call("postCreate", []);
		#end

		changeCur(0);
	}

	function reloadMenuOptions() {
		for (t in texts) {
			t.destroy();
		}
		texts = [];

		for (i in 0...options.length) {
			var text = new FlxText(100, 100 + (i * 60), FlxG.width, options[i]);
			text.setFormat(Paths.getPath('Funkin.otf', 'font'), 34, 0xFFFFFFFF, "left");
			text.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
			text.antialiasing = SaveData.data.antialiasing;
			text.scrollFactor.set(0, 0);
			texts.push(text);
			add(text);
		}

		curSelect = 0;
		changeCur(0);
	}

	override public function update(elapsed:Float) {
		if (Controls.BACK) {
			if (modeDifficultyChanging) {
				modeDifficultyChanging = false;
				if (PlayState.instance.isInCutscene)
					options = optionsCutscene;
				else
					options = defaultOptions;
				reloadMenuOptions();
			} else {
				resumeFunction();
				close();
			}
		}

		if (options.length > 0) {
			if (Controls.UI_UP)
				changeCur(-1);
			else if (Controls.UI_DOWN)
				changeCur(1);
		}

		if (Controls.ACCEPT) {
			if (!modeDifficultyChanging) {
				switch (options[curSelect]) {
					case "Resume":
						resumeFunction();
						close();
					case "Skip Cutscene":
						resumeFunction();
						if (PlayState.instance.isInCutscene)
							PlayState.instance.cutscene.skip();
						close();
					case "Restart Song":
						resumeFunction();
						var checkpoint = PlayState.instance.lastCheckpointBefore(RhythmCore.songPosition);
						if (PlayState.instance != null) {
							PlayState.startTime = checkpoint;
							PlayState.instance.rewindSong();
						}
						close();
					case "Change Difficulty":
						modeDifficultyChanging = true;
						options = [];
						for (diff in core.rhythm.DiffsUtils.difficulties) {
							options.push(diff.toUpperCase());
						}
						options.push('Exit to Menu');
						reloadMenuOptions();
					case "Options":
						openSubState(new funkinIE.menus.options.OptionsMenuSubstate([camSubStateBlur]));
					case "Exit to Menu":
						PlayStateConfig.blueBalled = 0;
						#if HSCRIPT_ALLOWED
						script.call("onExitMenu", []);
						#end
						exitMenu();
				}
			} else {
				if (options[curSelect] == 'Exit to Menu' || options[curSelect] == 'Back') {
					modeDifficultyChanging = false;
					if (PlayState.instance.isInCutscene)
						options = optionsCutscene;
					else
						options = defaultOptions;
					reloadMenuOptions();
				} else { // Change Difficulty
					var selectedDiffString = options[curSelect].toLowerCase();
					var diffIndex = core.rhythm.DiffsUtils.difficulties.indexOf(selectedDiffString);
					if (diffIndex == -1)
						diffIndex = 0;
					core.rhythm.DiffsUtils.diffCurrent = core.rhythm.DiffsUtils.difficulties[diffIndex];
					PlayStateConfig.blueBalled = 0;
					var currentSongName = PlayState.instance.songFolder;

					MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(currentSongName, diffIndex));
				}
			}
		}

		super.update(elapsed);

		#if HSCRIPT_ALLOWED
		if (script.hasScripts)
			script.call("postUpdate", [elapsed]);
		#end
	}

	public function exitMenu() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onExitMenuCancel", []))
			return;
		#end
		if (!PlayStateConfig.isStoryMode)
			MusicBeatState.switchState(() -> new funkinIE.menus.FreeplayState(), funkinIE.menus.FreeplayState.stickerPackFreeplay ?? 'default');
		else
			MusicBeatState.switchState(() -> new funkinIE.menus.StoryMenuState(), funkinIE.menus.StoryMenuState.stickerPackStory ?? 'default');
	}

	function resumeFunction() {
		if (PlayState.instance != null) {
			PlayState.instance.paused = false;
			PlayState.instance.countDown.resume();
		}
		if (pauseMenuMusic != null)
			pauseMenuMusic.pause();
		MasterAudio.stopMusic();
		#if HSCRIPT_ALLOWED
		script.call("onResumePause", []);
		#end
	}

	public function changeCur(change:Int) {
		curSelect += change;

		if (change != 0)
			core.audio.SoundFX.randomPitch(Paths.getPath('menus/scrollMenu', 'sound'), 0.9, 1, 0.7);

		if (curSelect >= options.length)
			curSelect = 0;
		if (curSelect < 0)
			curSelect = options.length - 1;

		for (i in 0...texts.length) {
			texts[i].alpha = (i == curSelect) ? 1.0 : 0.4;
		}
	}

	override function destroy() {
		for (t in texts)
			t.destroy();
		texts = null;
		text = null;

		for (info in infoSongs)
			info.destroy();
		infoSongs = null;

		if (pauseMenuMusic != null) {
			pauseMenuMusic.stop();
			FlxG.sound.list.remove(pauseMenuMusic, true);
			pauseMenuMusic.destroy();
			pauseMenuMusic = null;
		}

		super.destroy();
	}
}
