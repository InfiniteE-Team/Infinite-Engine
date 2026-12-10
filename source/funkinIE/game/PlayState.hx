package funkinIE.game;

// camera
import core.graphics.Camera;
import funkinIE.game.controllers.CameraController;
// notes
import funkinIE.game.controllers.NoteController;
// visuals
import core.graphics.sprites.FunkinSprite;
import funkinIE.game.controllers.CharacterController;
import funkinIE.game.controllers.HUDController;
import funkinIE.game.objects.sprites.Stage;
// songs
import core.rhythm.DiffsUtils;
import core.rhythm.RhythmCore;
import core.audio.GameAudio;
import core.schema.data.song.SongConfig;
import funkinIE.game.controllers.events.EventManager;
import funkinIE.game.objects.Countdown;

class PlayState extends MusicBeatState implements core.schema.interfaces.HotReloading {
	public static var instance:PlayState;

	// cameras
	public var camGame:Camera;
	public var camHUD:Camera;
	public var camOther:Camera;
	public var camSubtitles:Camera;

	public var cameraController:CameraController;

	public var subtitleManager:funkinIE.game.objects.Subtitle;

	/** SONG INFO!
	 * 
	 * There are two variables that contain information about the name of the music
	 * @param SONG  Here you will find all the information from the JSON.
	 * @param songFolder  Here you will find the name of the music folder.
	 * @param curSong  Here is the name of the music within `meta.song`.
	 */
	public static var SONG:SongConfig;

	public var songFolder(default, null):String = 'fresh';
	public var curSong(get, never):String;

	private function get_curSong():String {
		return SONG?.songName ?? SongConfig.getSongName(songFolder);
	}

	public var curDifficulty:Int = 0;

	public var countDown:Countdown;

	// notes
	public var gameAudio:GameAudio;
	public var events:EventManager;
	public var noteController:NoteController;
	public var modchartSystem:funkinIE.game.modchart.ModchartSystem;

	// public var windowMod:WindowModManager = null;
	// visuals
	public var chars:CharacterController;
	public var stage:Stage;
	public var controllerHUD:HUDController;

	// configs
	public var playStateConfig:PlayStateConfig; // data for health, strum line, etc

	public var osuMode:Bool = false;

	public var paused:Bool = false;
	public var isRewind:Bool = false;

	var hasEvents:Bool = false;

	public var isInCountdown:Bool = false;

	public static var startTime:Float = 0;

	#if VIDEO_ALLOWED
	public var cutscene:funkinIE.game.objects.cutscenes.Cutscene;
	#end
	public var isInCutscene:Bool = false;

	// loading state
	public var prebuilt:Bool = false;

	var prePhase:Int = 0;

	var songScript:Song = null;

	public function prebuildStep():Bool {
		switch (prePhase++) {
			case 0:
				instance = this;
				if (playStateConfig != null)
					playStateConfig.reset();

				SONG = new SongConfig();
				SONG.configSong(songFolder, DiffsUtils.difficulties[curDifficulty]);
			case 1:
				camGame = new Camera();
				camHUD = new Camera();
				camHUD.bgColor.alpha = 0;
				camOther = new Camera();
				camOther.bgColor.alpha = 0;
				camSubtitles = new Camera();
				camSubtitles.bgColor.alpha = 0;
				cameraController = new CameraController(camGame, camHUD);
				titleGameplay();
				setDiscordPresence();
			case 2:
				subtitleManager = new funkinIE.game.objects.Subtitle();
			case 3:
				cutscene = new funkinIE.game.objects.cutscenes.Cutscene();
				prebuilt = true;
				return true;
		}
		return false;
	}

	public function new(?songFolder:String, ?curDifficulty:Int = 0) {
		super();
		gameAudio = new GameAudio();
		events = new EventManager();
		playStateConfig = new PlayStateConfig();
		if (songFolder != null) {
			this.songFolder = songFolder;
		}
		this.curDifficulty = curDifficulty;
	}

	override public function create() {
		instance = this;

		startTime = 0;

		if (FlxG.mouse != null)
			FlxG.mouse.visible = false;

		PlayStateConfig.isPlaying = true;

		modding.vslice.VSliceHooks.reset();
		funkin.play.PlayState.instance = modding.vslice.VSlice.isActive() ? new funkin.play.PlayState(null, songFolder) : null;

		if (prebuilt)
			finishPrebuilt();
		else {
			while (!prebuilt)
				prebuildStep();
			finishPrebuilt();
		}
	}

	function finishPrebuilt() {
		#if HSCRIPT_ALLOWED
		startScript();
		callHook("onCreate", []);
		#end

		addCameras();

		add(gameAudio);

		if (SONG?.songData?.gameplay?.events != null) {
			for (e in SONG.songData.gameplay.events)
				if (e.name == 'Checkpoint')
					startTime = e.time;
		}

		loadSong();
		buildStageAndChars();

		controllerHUD = new HUDController(script);
		controllerHUD.cameras = [camHUD];
		add(controllerHUD);

		chars.rating = controllerHUD.combo;

		subtitleManager.cameras = [camSubtitles];
		add(subtitleManager);

		super.create();

		RhythmCore.reset(SONG.bpmSong);
		rhythmTracker.reset();

		buildStrumsAndNotes();

		// V-Slice modules set themselves up here, once the strumlines exist -JloorDev
		modding.vslice.VSliceHooks.dispatch('onSongLoaded',
			modding.vslice.VSliceHooks.event('SONG_LOADED', {id: songFolder, events: funkin.play.PlayState.instance?.songEvents ?? []}));
		modding.vslice.VSliceHooks.dispatch('onStateChangeEnd',
			modding.vslice.VSliceHooks.event('STATE_CHANGE_END', {targetState: funkin.play.PlayState.instance}));

		if (!cutscene.tryPlay(songFolder, 'intro', () -> startCountdown()))
			startCountdown();

		#if HSCRIPT_ALLOWED
		modding.scripting.ScriptedVars.gameplayVars(script, this);
		callHook("postCreate", []);
		#end
	}

	inline function setDiscordPresence() {
		#if DISCORD_ALLOWED
		core.api.DiscordAPI.instance.setPresence({
			details: 'Playing: ${curSong}',
			state: 'Difficulty: ' + DiffsUtils.difficulties[curDifficulty].toUpperCase(),
			largeImageKey: "album-volume1"
		});
		#end
	}

	inline function titleGameplay()
		lime.app.Application.current.window.title = modding.mods.ModData.ModConfig.title + " - Song: " + curSong;

	public function addCameras() {
		if (camGame != null)
			FlxG.cameras.reset(camGame);
		if (camHUD != null)
			FlxG.cameras.add(camHUD, false);
		if (camOther != null)
			FlxG.cameras.add(camOther, false);
		if (camSubtitles != null)
			FlxG.cameras.add(camSubtitles, false);
	}

	public function onHotReload():Void {
		#if HSCRIPT_ALLOWED
		if (script != null)
			script.hotReload();
		#end
		if (funkinIE.game.PlayState.instance != null)
			MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(songFolder, curDifficulty));
	}

	function buildStageAndChars():Void {
		#if HSCRIPT_ALLOWED
		callHook("buildStage", []);
		#end

		stage = new Stage(SONG.stage);
		cameraController.defaultZoom = stage.defaultZoom;
		cameraController.stageZoom = stage.defaultZoom;
		if (!osuMode)
			add(stage);

		chars = new CharacterController();
		if (!osuMode)
			stage.charLayer.add(chars);

		for (data in SONG.chars) {
			chars.loadCharacter(data.id, data.name, data.role, stage.charLayer, script);
			var char = cast(chars.get(data.id), funkinIE.game.objects.sprites.Character);
			applyStageProps(char, data.id);
			stage.addVSliceCharacter(char, vsliceCharType(data.role));
		}

		var opponentData = Lambda.find(SONG.chars, c -> CharacterController.namesOpponent.contains(c.role)) ?? (SONG.chars.length > 0 ? SONG.chars[0] : null);
		// V-Slice starts the camera on the opponent -JloorDev
		if (modding.vslice.VSlice.isActive() && opponentData != null) {
			var opponent = cast(chars.get(opponentData.id), funkinIE.game.objects.sprites.Character);
			// its layers only get placed on update -JloorDev
			opponent.update(0);
			var start = opponent.getCamPosition();
			cameraController.snapCameraTo(start.x, start.y);
		}
		if (!cameraController.existsCamEvents) {
			if (opponentData != null)
				cameraController.char = cast(chars.get(opponentData.id), funkinIE.game.objects.sprites.Character);
		}

		loadVSliceSong();

		#if HSCRIPT_ALLOWED
		callHook("postBuildStage", []);
		#end
	}

	static function vsliceCharType(role:String):String {
		if (CharacterController.namesPlayer.contains(role))
			return 'bf';
		if (CharacterController.namesOpponent.contains(role))
			return 'dad';
		return CharacterController.namesGf.contains(role) ? 'gf' : 'other';
	}

	function loadVSliceSong():Void {
		if (funkin.play.PlayState.instance == null)
			return;
		// in V-Slice a stage without a script is still currentStage, scripts reach props and characters through it -JloorDev
		if (funkin.play.PlayState.instance.currentStage == null) {
			var plain = new funkin.play.stage.Stage(SONG.stage);
			plain.host = stage;
			funkin.play.PlayState.instance.currentStage = plain;
		}
		modding.vslice.VSliceHooks.modEvents = modding.vslice.VSliceScripts.loadEvents();
		funkin.modding.module.ModuleHandler.modules = modding.vslice.VSliceScripts.loadModules();
		for (module in funkin.modding.module.ModuleHandler.modules) {
			modding.vslice.VSliceHooks.register(module);
			modding.vslice.VSliceHooks.call(module, 'onCreate', modding.vslice.VSliceHooks.event('CREATE'));
		}
		var song = modding.vslice.VSliceScripts.loadSongScript(songFolder);
		if (song == null)
			return;
		funkin.play.PlayState.instance.currentSongScript = song;
		modding.vslice.VSliceHooks.register(song);
		modding.vslice.VSliceHooks.call(song, 'onCreate', modding.vslice.VSliceHooks.event('CREATE'));
	}

	// reapply stage pos + camPos, Change Character resets them -JloorDev
	public function applyStageProps(char:funkinIE.game.objects.sprites.Character, id:String):Void {
		if (char == null || stage == null)
			return;
		stage.applyCharProps(char, id);
		var stageProps = stage.charProps.get(id);
		if (stageProps?.camPos != null) {
			char.cameraOffset.x += stageProps.camPos[0];
			char.cameraOffset.y += stageProps.camPos[1];
		}
	}

	function buildStrumsAndNotes():Void {
		noteController = new NoteController(SONG, SaveData.data.downscroll, SaveData.data.ghosttaping, script, playStateConfig, gameAudio);
		noteController.charController = chars;
		core.ConfigMain.controls.loadPreset(noteController.keys);

		countDown = new Countdown(0, 0, SONG.countdown);

		modchartSystem = new funkinIE.game.modchart.ModchartSystem(noteController);
		modchartSystem.cacheStrumBase();

		addStrumAndNotes();

		chars.initControllers(noteController, gameAudio, playStateConfig);
	}

	function addStrumAndNotes():Void {
		for (noteControl in [
			noteController.blackBacks,
			noteController.strums,
			noteController.sustains,
			noteController.notes,
			noteController.splashes,
			noteController.holdsplashes
		]) {
			noteControl.cameras = [camHUD];
			add(noteControl);
		}

		add(modchartSystem);

		if (SONG.songData.notes != null)
			noteController.generateNotes(startTime, SONG);

		hasEvents = SONG.songData.gameplay?.events != null;
		if (hasEvents) {
			events.loadEvents(SONG.songData.gameplay.events);
			// V-Slice fires them when the song reaches 0 -JloorDev
			if (!modding.vslice.VSlice.isActive())
				events.updateEvents(0);
			if (startTime > 0) {
				events.applyEventsBefore(startTime);
				rhythmTracker.setLastStep(Math.floor(startTime / RhythmCore.stepInMs) - 1);
			}
		}
	}

	public function lastCheckpointBefore(pos:Float):Float {
		var t:Float = 0;
		for (e in SONG.songData.gameplay?.events ?? [])
			if (e.name == 'Checkpoint' && e.time < pos)
				t = e.time;
		return t;
	}

	// Code Song
	public function loadSong() {
		if (SONG == null || SONG.songData == null)
			return;

		gameAudio.loadSong(SONG, SONG.needVoices, endSong);
		gameAudio.pauseAll();
		RhythmCore.pause(gameAudio);

		if (startTime > 0)
			gameAudio.setTime(startTime);
	}

	var vsliceCountdownHeld:Bool = false;
	var skipVSliceCountdown:Bool = false;
	var vsliceHeldTime:Float = 0;
	var vsliceHeldFailures:Int = 0;

	var resumingAfterIntro:Bool = false;

	public function resumeVSliceCountdown(force:Bool = false):Void {
		if (!vsliceCountdownHeld)
			return;
		vsliceCountdownHeld = false;
		resumingAfterIntro = true;
		startCountdown(force);
		resumingAfterIntro = false;
	}

	public function startCountdown(skipVSlice:Bool = false) {
		isRewind = false;
		var countdownEvent = modding.vslice.VSliceHooks.event('COUNTDOWN_START');
		if (!skipVSlice)
			modding.vslice.VSliceHooks.dispatch('onCountdownStart', countdownEvent);
		if (countdownEvent.eventCanceled == true && funkin.play.PlayState.instance?.isInCountdown == true) {
			countdownEvent.eventCanceled = false;
			skipVSliceCountdown = true;
		}
		if (countdownEvent.eventCanceled == true) {
			// hold the song before the countdown while the intro plays -JloorDev
			RhythmCore.songPosition = -(60 / SONG.bpmSong) * 1000 * 5;
			vsliceCountdownHeld = true;
			vsliceHeldTime = 0;
			vsliceHeldFailures = modding.vslice.VSliceHooks.failures;
			return;
		}
		if (funkin.play.PlayState.instance != null)
			funkin.play.PlayState.instance.isInCountdown = true;
		#if HSCRIPT_ALLOWED
		callHook("onCountdown", []);
		#end
		isInCountdown = true;

		var crochet:Float = (60 / SONG.bpmSong) * 1000;
		RhythmCore.songPosition = startTime > 0 ? startTime : -crochet * 4;
		rhythmTracker.syncTo();
		if (modding.vslice.VSlice.isActive()) {
			// same as above, the camera events need the characters in place -JloorDev
			for (data in SONG.chars)
				cast(chars.get(data.id), funkinIE.game.objects.sprites.Character)?.update(0);
			// after an intro, ease into the start camera over the countdown -JloorDev
			events.applyStartCameraEvents(resumingAfterIntro ? 16 : null);
		}

		countDown.cameras = [camOther];
		countDown.onComplete = initSong;

		if (startTime > 0) {
			countDown.onComplete();
			return;
		}

		add(countDown);

		var skipThis = countDown.skipCountdown || skipVSliceCountdown;
		skipVSliceCountdown = false;
		if (!skipThis) {
			countDown.onCountdown();
			if (chars != null)
				chars.danceAll();
		} else {
			RhythmCore.songPosition = 0;
			countDown.onComplete();
		}
	}

	public function initSong() {
		isInCountdown = false;
		gameAudio.playAll();
		RhythmCore.resume(gameAudio);

		if (startTime > 0) {
			gameAudio.setTime(startTime);
			RhythmCore.songPosition = startTime;
		}
		if (funkin.play.PlayState.instance != null)
			funkin.play.PlayState.instance.isInCountdown = false;
		modding.vslice.VSliceHooks.dispatch('onCountdownEnd', modding.vslice.VSliceHooks.event('COUNTDOWN_END'));
		modding.vslice.VSliceHooks.dispatch('onSongStart', modding.vslice.VSliceHooks.event('SONG_STARTED'));
		#if HSCRIPT_ALLOWED
		callHook("postSongStart", []);
		#end
	}

	var endSongCalled:Bool = false;

	public function endSong() {
		if (endSongCalled)
			return;
		endSongCalled = true;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onEndSongCancel', []))
			return;
		#end

		#if HSCRIPT_ALLOWED
		callHook('onEndSong', []);
		#end

		modding.vslice.VSliceHooks.dispatch('onSongEnd', modding.vslice.VSliceHooks.event('SONG_END'));

		cameraController.char = null;

		if (chars.dad != null && chars.boyfriend != null)
			cameraController.centerCamera(chars.dad, chars.boyfriend, true);
		else
			cameraController.isLock = true;

		flixel.tweens.FlxTween.tween(cameraController.camPoint, {y: cameraController.camPoint.y - 200}, 1, {ease: flixel.tweens.FlxEase.quadOut});

		#if VIDEO_ALLOWED
		var doTransition = () -> {
		#end
			if (!PlayStateConfig.isStoryMode) {
				core.config.SaveScore.saveSong(songFolder, PlayStateConfig.score, curDifficulty);
				new flixel.util.FlxTimer().start(0.9, (_) -> {
					modding.scripting.types.ScriptClass.switchState('ResultScreen');
				});
			} else {
				PlayStateConfig.storyScore += PlayStateConfig.score;
				if (PlayStateConfig.storyPlaylist.length > 0) {
					var nextSong = PlayStateConfig.storyPlaylist[0];
					PlayStateConfig.storyPlaylist.shift();
					new flixel.util.FlxTimer().start(0.9, (_) -> {
						MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(nextSong, curDifficulty));
					});
				} else {
					core.config.SaveScore.saveWeek(PlayStateConfig.storyWeekName, PlayStateConfig.storyScore, curDifficulty);
					new flixel.util.FlxTimer().start(0.9, (_) -> {
						PlayStateConfig.isStoryMode = false;
						PlayStateConfig.storyScore = 0;
						modding.scripting.types.ScriptClass.switchState('ResultScreen');
					});
				}
			}
		#if VIDEO_ALLOWED
		};
		if (cutscene == null || !cutscene.tryPlay(songFolder, 'end', doTransition))
			doTransition();
		#end

		#if HSCRIPT_ALLOWED
		callHook('postEndSong', []);
		#end

		PlayStateConfig.blueBalled = 0;
	}

	// Other screens idk
	public function pauseMenu() {
		if (paused)
			return;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onPauseCancel', []))
			return;
		#end

		#if VIDEO_ALLOWED
		cutscene?.pause();
		#end

		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		countDown.pause();

		FlxG.sound.pause();
		gameAudio.pauseAll();
		RhythmCore.pause(gameAudio);
		#if HSCRIPT_ALLOWED
		callHook('onPause', []);
		#end
		modding.vslice.VSliceHooks.dispatch('onPause', modding.vslice.VSliceHooks.event('PAUSE'));
		events?.videos.pause();

		flixel.tweens.FlxTween.globalManager.forEach((tween:flixel.tweens.FlxTween) -> {
			if (tween.active) {
				tween.active = false;
			}
		});

		openSubState(new PauseMenuSubstate());

		#if HSCRIPT_ALLOWED
		callHook('postPauseMenu', []);
		#end
	}

	public function isDeath() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onDeath', []))
			return;
		#end

		PlayStateConfig.blueBalled++;
		modding.vslice.VSliceHooks.dispatch('onGameOver', modding.vslice.VSliceHooks.event('GAME_OVER'));
		events?.videos.pause();

		persistentUpdate = false;
		persistentDraw = false;
		paused = true;

		FlxG.sound.music?.stop();
		if (gameAudio != null)
			gameAudio.stopAll();
		RhythmCore.pause(gameAudio);

		openSubState(new GameOverSubstate());
	}

	override public function closeSubState():Void {
		super.closeSubState();
		#if VIDEO_ALLOWED
		cutscene?.resume();
		#end
		paused = false;
		RhythmCore.resume(gameAudio);

		#if HSCRIPT_ALLOWED
		callHook('onResume', []);
		#end
		modding.vslice.VSliceHooks.dispatch('onResume', modding.vslice.VSliceHooks.event('RESUME'));
		events?.videos.resume();

		flixel.tweens.FlxTween.globalManager.forEach((tween:flixel.tweens.FlxTween) -> {
			if (!tween.active)
				tween.active = true;
		});
		gameAudio.resumeAll();
		gameAudio.resyncVocals();
	}

	override function onFocusLost():Void {
		#if HSCRIPT_ALLOWED
		callHook('onFocusLost', []);
		#end
		pauseMenu();
	}

	override function onFocus():Void {
		#if HSCRIPT_ALLOWED
		callHook('onFocus', []);
		#end

		#if HSCRIPT_ALLOWED
		callHook('postFocus', []);
		#end
	}

	#if HSCRIPT_ALLOWED
	function startScript() {
		initScript();
		script.loadFolder('game/songs/$songFolder/scripts');
		script.loadFolder('game');
		script.executeAll();

		songScript = script.findSongScript();
	}

	function callHook(name:String, ?args:Array<Dynamic>):Void {
		if (args == null)
			args = [];
		script.call(name, args);
	}
	#end

	public function rewindSong():Void {
		#if HSCRIPT_ALLOWED
		if (script != null) {
			callHook("onDestroy", []);
			script.destroy();
			script = null;
		}
		#end

		core.system.Memory.clearGC();

		endSongCalled = false;
		isRewind = true;

		cutscene?.destroy();
		cutscene = new funkinIE.game.objects.cutscenes.Cutscene();

		modding.vslice.VSliceHooks.dispatch('onSongRetry', modding.vslice.VSliceHooks.event('SONG_RETRY'));
		if (chars != null)
			for (c in chars.registry)
				if (Std.isOfType(c, funkinIE.game.objects.sprites.Character)
					&& cast(c, funkinIE.game.objects.sprites.Character).vslice != null)
					modding.vslice.VSliceHooks.call(cast(c, funkinIE.game.objects.sprites.Character).vslice, 'resetCharacter', true);

		core.graphics.shaders.CustomShader.clearAll();

		gameAudio.stopAll();

		if (modchartSystem != null) {
			modchartSystem.destroy();
		}

		if (noteController != null) {
			for (noteControl in [
				noteController.blackBacks,
				noteController.strums,
				noteController.sustains,
				noteController.notes,
				noteController.splashes,
				noteController.holdsplashes
			]) {
				if (noteControl != null)
					remove(noteControl);
			}
			noteController.destroy();
			noteController = null;
		}

		if (events != null) {
			events.destroy();
			events = new EventManager();
		}

		RhythmCore.reset(SONG.bpmSong);
		rhythmTracker.reset(); // reset steps and beats

		if (playStateConfig != null)
			playStateConfig.reset();

		#if HSCRIPT_ALLOWED
		startScript();
		callHook("onCreate", []);
		#end

		if (controllerHUD != null) {
			controllerHUD.destroy();
			controllerHUD = null;
			controllerHUD = new HUDController(script);
			controllerHUD.cameras = [camHUD];
			add(controllerHUD);

			chars.rating = controllerHUD.combo;
		}

		#if HSCRIPT_ALLOWED
		callHook('onRewind', []);
		#end

		if (countDown != null) {
			countDown.pause();
			remove(countDown);
			countDown.destroy();
			countDown = null;
		}

		buildStrumsAndNotes();

		startCountdown();

		if (chars != null)
			chars.resetAll();

		#if HSCRIPT_ALLOWED
		modding.scripting.ScriptedVars.gameplayVars(script, this);
		callHook("postCreate", []);
		#end

		flixel.tweens.FlxTween.cancelTweensOf(cameraController);

		#if HSCRIPT_ALLOWED
		callHook('postRewind', []);
		if (stage != null)
			stage.postRewind();
		#end
	}

	override public function update(elapsed:Float) {
		#if HSCRIPT_ALLOWED
		if (script != null && script.hasScripts)
			callHook("onUpdate", [elapsed]);
		#end

		super.update(elapsed);

		if (!paused)
			modding.vslice.VSliceHooks.dispatch('onUpdate', modding.vslice.VSliceHooks.event('UPDATE', {elapsed: elapsed}));

		if (vsliceCountdownHeld && !paused && !isInCutscene) {
			vsliceHeldTime += elapsed;
			if (modding.vslice.VSliceHooks.failures > vsliceHeldFailures || vsliceHeldTime > 60) {
				Console.log('[V-Slice] the song script held the countdown and its cutscene did not finish, starting the song', true);
				if (camHUD != null) {
					camHUD.visible = true;
					camHUD.alpha = 1;
				}
				if (funkin.play.PlayState.instance != null)
					funkin.play.PlayState.instance.isInCutscene = false;
				resumeVSliceCountdown(true);
			}
		}

		if (FlxG.keys.justPressed.SEVEN && core.ConfigMain.globalData.developerMode) {
			modding.editors.GameplayEditor.SONG = SONG;
			// instance is null when the editor opens, so I pass folder and diff here -JloorDev
			modding.editors.GameplayEditor.folder = songFolder;
			modding.editors.GameplayEditor.diff = DiffsUtils.difficulties[curDifficulty];
			MusicBeatState.switchState(() -> new modding.editors.GameplayEditor());
		}

		if (!paused && !isInCutscene && !vsliceCountdownHeld) {
			RhythmCore.songPosition += elapsed * 1000;

			if (!isInCountdown && gameAudio != null && gameAudio.inst != null && gameAudio.inst.playing)
			{
        		final window:Float = 20;

				if (Math.abs(gameAudio.inst.time - RhythmCore.songPosition) >= window)
					RhythmCore.songPosition = gameAudio.inst.time;
			}
		}

		if (gameAudio != null && chars != null && SONG != null)
			gameAudio.volumeVocs(SONG, chars.isPlayerMissing(), elapsed);

		if (!paused) {
			if (cameraController != null)
				cameraController.update(elapsed);

			if (noteController != null)
				noteController.update(RhythmCore.songPosition);

			if (playStateConfig != null && playStateConfig.health <= 0)
				isDeath();

			if (hasEvents && events != null)
				events.updateEvents(RhythmCore.songPosition);

			if (chars != null) {
				if (!osuMode)
					chars.isSinging(noteController);

				if (!isInCutscene)
					chars.processInput(noteController, gameAudio, playStateConfig);

				if (!osuMode && cameraController != null) {
					if (!cameraController.existsCamEvents) {
						var singing = chars.getActiveSingingChar();
						if (singing != null)
							cameraController.char = singing;
					}
				}
			}
		}

		if (Controls.ACCEPT)
			pauseMenu();

		if (Controls.GAME_DEATH && !isInCountdown)
			isDeath();

		#if HSCRIPT_ALLOWED
		if (script != null && script.hasScripts)
			callHook("postUpdate", [elapsed]);
		#end
	}

	override public function stepHit(step:Int) {
		super.stepHit(step);

		gameAudio.resyncVocals();
		modding.vslice.VSliceHooks.dispatch('onStepHit', modding.vslice.VSliceHooks.event('SONG_STEP_HIT', {step: step}));
		funkin.Conductor.stepHit.dispatch();

		#if HSCRIPT_ALLOWED
		if (stage != null)
			stage.onStepHit(step);
		#end
	}

	override public function beatHit(beat:Float) {
		super.beatHit(beat);

		if (cameraController.bopEvery > 0 && beat % cameraController.bopEvery == 0)
			cameraController.bumpZoom();

		if (controllerHUD != null)
			controllerHUD.beatHit(beat);

		if (!osuMode || !paused)
			chars.danceAll();

		if (stage != null)
			stage.onBeatHit(beat);
		modding.vslice.VSliceHooks.dispatch('onBeatHit', modding.vslice.VSliceHooks.event('SONG_BEAT_HIT', {beat: Std.int(beat), step: Std.int(beat * 4)}));
		funkin.Conductor.beatHit.dispatch();

		#if HSCRIPT_ALLOWED
		callHook('postBeatHit', [beat]);
		#end
	}

	override public function destroy() {
		PlayStateConfig.isPlaying = false;

		var songScript = funkin.play.PlayState.instance?.currentSongScript;
		if (songScript != null)
			modding.vslice.VSliceHooks.call(songScript, 'onDestroy', modding.vslice.VSliceHooks.event('DESTROY'));

		if (FlxG.mouse != null)
			FlxG.mouse.visible = true;

		if (camGame != null)
			camGame.destroy();
		if (camHUD != null)
			camHUD.destroy();
		if (camOther != null)
			camOther.destroy();
		if (camSubtitles != null)
			camSubtitles.destroy();

		if (cameraController != null)
			cameraController.destroy();
		if (gameAudio != null)
			gameAudio.destroy();
		if (chars != null)
			chars.destroy();

		if (countDown != null)
			countDown.destroy();

		if (modchartSystem != null) {
			modchartSystem.destroy();
			modchartSystem = null;
		}

		if (noteController != null)
			noteController.destroy();

		if (events != null)
			events.destroy();

		if (cameraController != null) {
			flixel.tweens.FlxTween.cancelTweensOf(cameraController);
		}

		events = null;

		if (stage != null)
			stage.destroy();

		instance = null;
		chars = null;
		gameAudio = null;
		stage = null;

		// cameras
		camGame = null;
		camHUD = null;
		camOther = null;
		camSubtitles = null;

		noteController = null;

		cameraController = null;

		lime.app.Application.current.window.title = modding.mods.ModData.ModConfig.title;

		core.graphics.shaders.CustomShader.clearAll();

		if (cutscene != null) {
			cutscene.destroy();
			cutscene = null;
		}

		super.destroy();

		core.system.Memory.clearGlobalCache();

		modding.vslice.VSliceHooks.reset();
		funkin.play.PlayState.instance = null;
	}
}
