package modding.editors;

import core.assets.Library;
import core.graphics.Camera;
import flixel.util.FlxColor;
import funkinIE.game.audio.SongAudio;
import core.schema.data.song.SongConfig;
import core.schema.data.song.SongData.NoteDataUtil;
import flixel.addons.display.FlxGridOverlay;
import modding.editors.gameplay.ChartDefaults;
import modding.editors.gameplay.EditorWidgets;
import modding.editors.gameplay.PreviewEvents;
import funkinIE.game.controllers.events.EventManager;
import funkinIE.game.objects.sprites.Subtitle;
import funkinIE.game.objects.sprites.hud.Icon;
import core.assets.NoteSkinLoader;
import flixel.FlxSprite;

typedef NoteEntry = {
	var data:core.schema.data.song.SongData.NoteData;
	var head:FlxSprite;
	var tail:FlxSprite;

	var mark:FlxSprite;

	var typeMark:FlxSprite;

	// same as being in `selected`, but O(1) to check on big charts -JloorDev
	var ?isSelected:Bool;
}

typedef EventEntry = {
	var data:core.schema.data.song.SongData.EventsData;
	var box:FlxSprite;
	var label:flixel.text.FlxText;
}

typedef ChartSnapshot = {
	var notes:Array<core.schema.data.song.SongData.NoteData>;
	var events:Array<core.schema.data.song.SongData.EventsData>;
}

class GameplayEditor extends MusicBeatState {
	var acceptOption:Bool = false;

	public var songAudio:SongAudio = new SongAudio();

	public static var SONG:SongConfig;

	var isPlaying:Bool = false;

	var GRID_SIZE:Int = 32;
	var COLUMNS:Int = 4;

	static final GRID_X:Float = 100;

	static final CHUNK_ROWS:Int = 64;

	static final PREVIEW_SCALE:Float = 0.85;
	static final PREVIEW_TOP:Int = 128;

	static final HEADER_H:Int = 86;
	static final HEADER_COLOR:Int = 0xFF461546;
	static final HEADER_LINE_COLOR:Int = 0xFF8585A3;
	static final ICON_SIZE:Float = 52;

	public static var diff:String = null;

	public static var folder:String = null;

	public static function open(song:String, diffName:String = 'normal', bpm:Float = 120, stage:String = 'stage'):Void {
		var config = new SongConfig();
		try {
			config.configSong(song, diffName);
		} catch (e:Dynamic) {
			trace('GameplayEditor: could not read "$song" ($diffName): $e');
			config.songData = null;
		}

		if (config.songData == null) {
			config.songData = ChartDefaults.blankChart(song, bpm, stage);
			config.songName = song;
			config.bpmSong = config.songData.meta.bpm;
			config.stage = stage;
			config.chars = config.songData.gameplay.chars;
		}

		SONG = config;
		diff = diffName;
		folder = song;
		MusicBeatState.switchState(() -> new GameplayEditor());
	}

	static var askForNewChart:Bool = false;

	static var resumeActive:Bool = false;
	static var resumeDirty:Bool = false;
	static var resumePosition:Float = 0;
	static var resumeRow:Int = 0;
	static var resumeMetaTarget:String = 'chart';
	static var resumeEventsTarget:String = 'chart';

	var metaTarget:String = 'chart';

	var eventsTarget:String = 'chart';

	static final SAVE_TARGETS:Array<String> = ['chart', 'diff', 'song'];

	var removeArmed:Int = -1;

	public static function openNew():Void {
		askForNewChart = true;
		open('untitled', 'normal', ChartDefaults.DEFAULT_BPM);
	}

	static final NOTE_COLORS:Array<Int> = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];

	var gridChunks:flixel.group.FlxGroup;
	var noteGroup:flixel.group.FlxGroup;
	var playhead:FlxSprite;

	var charColumnOffset:Map<String, Int> = new Map();
	var columnLabels:Array<{
		id:String,
		text:String,
		role:String,
		column:Int,
		lanes:Int
	}> = [];
	var noteBitmaps:Array<openfl.display.BitmapData> = [];

	var arrowTemplates:Map<String, Array<funkinIE.game.objects.sprites.notes.Note>> = new Map();
	var charSkins:Map<String, String> = new Map();

	var camEditor:Camera;
	var camHud:Camera;
	var camGameplay:Camera;
	var camSubtitles:Camera;
	var previewSubtitle:Subtitle;

	var director:PreviewEvents = null;
	var previewLabel:flixel.text.FlxText;
	var previewDirty:Bool = false;
	var previewLastPos:Float = -1;

	var columnOwners:Array<{char:String, lane:Int}> = [];
	var noteEntries:Array<NoteEntry> = [];
	var totalSteps:Int = 0;
	var hoverBox:FlxSprite;
	var mousePoint:flixel.math.FlxPoint = flixel.math.FlxPoint.get();

	var selected:Array<NoteEntry> = [];
	var moveOrigins:Array<{entry:NoteEntry, col:Int, time:Float}> = null;
	var moveAnchorCol:Int = 0;
	var moveAnchorRow:Float = 0;
	var moveDeltaCol:Int = 0;
	var moveDeltaRows:Float = 0;
	var boxActive:Bool = false;
	var boxStartX:Float = 0;
	var boxStartY:Float = 0;
	var boxBase:Array<NoteEntry> = [];
	var boxSprite:FlxSprite;

	var dragEntry:NoteEntry = null;
	var dragStartRow:Float = 0;

	var sortedNotes:Array<core.schema.data.song.SongData.NoteData> = [];
	var sustainNotes:Array<core.schema.data.song.SongData.NoteData> = [];
	var noteIndex:Int = 0;

	var previousLogInScreen:Null<Bool> = null;

	var dirty:Bool = false;
	var leaveArmed:Bool = false;
	var statusText:flixel.text.FlxText;
	var helpText:flixel.text.FlxText;
	var helpBar:FlxSprite;
	var nowLabel:flixel.text.FlxText;

	var songDir:String = '';
	var chartDiff:String = 'normal';

	var ready:Bool = false;
	var isNewChart:Bool = false;

	var hasAudio:Bool = false;
	var audioDirty:Bool = false;
	var songLength:Float = 0;

	static final SILENT_MIN_MS:Float = 120000;

	var startupNotes:Array<String> = [];

	var headerGroup:flixel.group.FlxGroup;

	var previewW:Int = 0;
	var previewH:Int = 0;

	static final MAX_UNDO:Int = 100;

	var undoStack:Array<ChartSnapshot> = [];
	var redoStack:Array<ChartSnapshot> = [];
	var moveSnapshot:ChartSnapshot = null;

	static final SNAPS:Array<Int> = [4, 8, 12, 16, 20, 24, 32, 48, 64];
	static final SPEEDS:Array<Float> = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2];

	var snapIndex:Int = 3;
	var speedIndex:Int = 3;
	var noteType:String = 'normal';
	var customTypes:Array<String> = [];
	var metronome:Bool = false;
	var hitsounds:Bool = false;
	var toolText:flixel.text.FlxText;

	var clipboard:Array<{col:Int, dt:Float, data:core.schema.data.song.SongData.NoteData}> = [];

	var eventGroup:flixel.group.FlxGroup;
	var eventEntries:Array<EventEntry> = [];

	// steps <-> ms through the song's BPM changes, the grid is laid out in steps -JloorDev
	var bpmMap:core.rhythm.BpmMap = new core.rhythm.BpmMap(120);
	var bpmMapKey:String = '';
	var lastEventName:String = 'Camera Follow';

	var panel:OptionPanel;
	var panelMode:String = '';
	var panelRow:Int = 0;
	var panelEvent:EventEntry = null;
	var panelUndoPushed:Bool = false;
	var prompt:TextPrompt = new TextPrompt();

	var lastPosition:Float = 0;

	var stage:funkinIE.game.objects.sprites.Stage;
	var chars:funkinIE.game.controllers.CharacterController;

	var infoHUD:InfoHUD;

	var railX:Float = 0;
	var railW:Int = 0;
	var toolCard:FlxSprite;
	var helpTopLine:FlxSprite;

	static var viewState:Array<Bool> = [true, true, true, true];

	var menuBar:MenuBar;
	var mouseUsed:Bool = false;
	var overMenu:Bool = false;
	var menuEscape:Bool = false;

	static final SCROLL_MS:Float = 100.0;

	public function new() {
		super();
	}

	function initializeCameras() {
		camEditor = new Camera();
		camHud = new Camera();
		camHud.bgColor.alpha = 0;

		FlxG.cameras.reset(camEditor);
		FlxG.cameras.add(camHud, false);
	}

	override public function create() {
		super.create();

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		songDir = folder != null && folder != '' ? folder : (funkinIE.game.PlayState.instance?.songFolder ?? 'untitled');
		#if sys
		var resolvedDir = resolveSongDir(songDir);
		if (resolvedDir != null)
			songDir = resolvedDir;
		#end
		folder = null;
		chartDiff = pickDiffName();
		diff = null;

		funkinIE.game.PlayState.instance = null;

		#if DISCORD_ALLOWED
		core.api.DiscordAPI.instance.setPresence({
			details: "Editing " + SongConfig.getSongName(songDir, chartDiff),
			state: 'Difficulty: ' + core.rhythm.DiffsUtils.difficulties[funkinIE.menus.FreeplayState.curDiff].toUpperCase(),
			largeImageKey: "ge"
		});
		#end

		previousLogInScreen = SaveData.data.logInScreen;
		SaveData.data.logInScreen = false;
		Console.updateVisibility();

		if (core.ui.FPSCounter.instance != null)
			core.ui.FPSCounter.instance.visible = false;

		initializeCameras();

		var askNow:Bool = askForNewChart;
		askForNewChart = false;

		final bg = new FlxSprite().loadGraphic(Paths.image('menus/menuBG2'));
		bg.antialiasing = SaveData.data.antialiasing;
		bg.scrollFactor.set(0, 0);
		bg.screenCenter();
		add(bg);

		try {
			buildEditor();
			ready = true;
			if (askNow)
				askNewChart(0);
			if (resumeActive)
				resumeAfterRestart();
		} catch (e:Dynamic) {
			ready = false;
			showFatal(e);
		}

		FlxG.mouse.visible = true;
	}

	#if sys
	static function resolveSongDir(name:String):String {
		var basePath = 'assets/game/songs';
		if (Paths.exists(basePath)) {
			for (entry in sys.FileSystem.readDirectory(basePath)) {
				if (entry.toLowerCase() == name.toLowerCase())
					return entry;
			}
		}
		if (modding.mods.ModsRegistry.onMod && modding.mods.ModsRegistry.currentMod != '') {
			var modPath = 'mods/${modding.mods.ModsRegistry.currentMod}/game/songs';
			if (Paths.exists(modPath)) {
				for (entry in sys.FileSystem.readDirectory(modPath)) {
					if (entry.toLowerCase() == name.toLowerCase())
						return entry;
				}
			}
		}
		return name;
	}
	#end

	function restartEditor():Void {
		resumeActive = true;
		resumeDirty = dirty;
		resumePosition = RhythmCore.songPosition;
		resumeRow = panelRow;
		resumeMetaTarget = metaTarget;
		resumeEventsTarget = eventsTarget;
		folder = songDir;
		diff = chartDiff;
		prompt.close(false);
		setStatus('Reopening the editor with the new columns...', 0xFFFFCC33);
		FlxG.switchState(() -> new GameplayEditor());
	}

	function resumeAfterRestart():Void {
		resumeActive = false;
		metaTarget = resumeMetaTarget;
		eventsTarget = resumeEventsTarget;
		if (resumeDirty) {
			dirty = true;
			setStatus('Unsaved changes (${DesktopAPI.commandKey}+S to save)', 0xFFFFCC33);
		}

		var pos:Float = Math.max(0, resumePosition);
		RhythmCore.songPosition = pos;
		if (hasAudio)
			songAudio.setTime(pos);

		openPanel('setup');
		panelRow = Std.int(Math.max(0, Math.min(resumeRow, panelRowCount() - 1)));
		refreshPanel();
	}

	function uniqueCharId(base:String):String {
		var id:String = base;
		var n:Int = 2;
		while (charIds().contains(id))
			id = base + (n++);
		return id;
	}

	function addCharacter(fileName:String):Void {
		fileName = StringTools.trim(fileName);
		if (fileName == '')
			return;

		try {
			var id:String = uniqueCharId(safeName(fileName, 'char'));
			SONG.chars.push({
				id: id,
				name: fileName,
				role: 'opponent',
				strums: {position: [385, 0]}
			});
			SONG.songData.gameplay.chars = SONG.chars;
			Console.log('GameplayEditor: added character "$id" ($fileName)');
			restartEditor();
		} catch (e:Dynamic) {
			Console.log('GameplayEditor: could not add the character: $e', true);
			setStatus('Could not add the character: $e', 0xFFFF5555);
		}
	}

	function removeCharacter(index:Int):Void {
		if (index < 0 || index >= SONG.chars.length)
			return;
		if (SONG.chars.length <= 1) {
			setStatus('A chart needs at least one character.', 0xFFFF5555);
			return;
		}

		var id:String = SONG.chars[index].id;
		SONG.chars.splice(index, 1);
		SONG.songData.gameplay.chars = SONG.chars;
		SONG.songData.notes = [for (n in SONG.songData.notes) if (n.char != id) n];
		restartEditor();
	}

	function cycleRole(index:Int):Void {
		if (index < 0 || index >= SONG.chars.length)
			return;

		var c = SONG.chars[index];
		c.role = cycleName(['player', 'opponent', 'gf'], c.role ?? '', 1);
		restartEditor();
	}

	function safe(step:String, fn:() -> Void):Bool {
		try {
			fn();
			return true;
		} catch (e:Dynamic) {
			trace('GameplayEditor: "$step" failed: $e');
			startupNotes.push('Could not build the $step: $e');
			return false;
		}
	}

	function setupAudio():Void {
		add(songAudio);

		Paths.currentSong = songDir;
		safe('audio', () -> {
			songAudio.loadSong(SONG, SONG.needVoices, endSong);
			songAudio.pauseAll();
		});

		hasAudio = songAudio.inst != null && songAudio.inst.soundPath != null;

		if (hasAudio) {
			songAudio.inst.onLoaded = () -> {
				songLength = songAudio.inst.length;
				buildGrid(songLength);
			};
		} else
			Console.log('Error loading the audio');
	}

	function reloadAudio():Void {
		audioDirty = false;
		if (isPlaying)
			togglePlay();

		songAudio.stopAll();
		remove(songAudio, true);
		songAudio.destroy();
		songAudio = new SongAudio();
		setupAudio();

		songLength = songLengthMs();
		buildGrid(songLength);

		if (hasAudio) {
			songAudio.setTime(RhythmCore.songPosition);
			applySpeed();
		}

		var missing:Array<String> = missingAudio();
		if (missing.length > 0)
			setStatus('Audio not found: ${missing.join(', ')}', 0xFFFF5555);
	}

	function missingAudio():Array<String> {
		var names:Array<String> = ['Inst' + (SONG.instPrefix ?? '')];
		if (SONG.needVoices) {
			var vocs:Array<String> = [for (v in (SONG.vocs ?? [])) if (v != null && v != '') v];
			if (vocs.length == 0)
				names.push('Voices' + (SONG.vocPrefix ?? ''));
			else
				names = names.concat(vocs);
		}

		return names.filter(name -> {
			while (Paths.songAudio(name) == null && name.lastIndexOf('-') > 0)
				name = name.substr(0, name.lastIndexOf('-'));
			return Paths.songAudio(name) == null;
		});
	}

	function buildEditor():Void {
		prepareChart();

		setupAudio();

		RhythmCore.reset(SONG.bpmSong);
		tracker.reset();

		songLength = songLengthMs();
		syncBpmMap(true);

		buildColumns();
		buildGrid(songLength);
		buildNotes();
		buildEvents();
		safe('gameplay preview', buildGameplayView);
		prepareSinging();

		playhead = new FlxSprite(GRID_X, FlxG.height * 0.5).makeGraphic(GRID_SIZE * (COLUMNS + 1), 4, FlxColor.YELLOW);
		playhead.scrollFactor.set(0, 0);
		add(playhead);

		nowLabel = new flixel.text.FlxText(GRID_X - 44, FlxG.height * 0.5 - 8, 40, 'NOW', 12);
		nowLabel.setFormat(null, 12, FlxColor.YELLOW, RIGHT, OUTLINE, FlxColor.BLACK);
		nowLabel.scrollFactor.set(0, 0);
		nowLabel.cameras = [camHud];
		add(nowLabel);

		hoverBox = new FlxSprite().makeGraphic(GRID_SIZE, GRID_SIZE, 0x55FFFFFF);
		hoverBox.visible = false;
		add(hoverBox);

		boxSprite = new FlxSprite().makeGraphic(1, 1, 0x55FFFF66);
		boxSprite.visible = false;
		add(boxSprite);

		layoutRail();

		infoHUD = new InfoHUD(railX, MenuBar.HEIGHT + 6, railW);
		infoHUD.cameras = [camHud];
		add(infoHUD);

		safe('role headers', buildHeaders);

		helpBar = new FlxSprite(0, FlxG.height - 76).makeGraphic(FlxG.width, 76, 0xF00E0E14);
		helpBar.scrollFactor.set(0, 0);
		helpBar.cameras = [camHud];
		add(helpBar);

		helpTopLine = new FlxSprite(0, FlxG.height - 76).makeGraphic(FlxG.width, 1, EditorWidgets.CARD_BORDER);
		helpTopLine.scrollFactor.set(0, 0);
		helpTopLine.cameras = [camHud];
		add(helpTopLine);

		helpText = new flixel.text.FlxText(GRID_X, FlxG.height - 70, 0, '', 12);
		helpText.setFormat(null, 12, 0xFFE4E4EE, LEFT, OUTLINE, FlxColor.BLACK);
		helpText.applyMarkup('<k>Top menus<k> everything with the mouse   <k>Click<k> note   <k>Drag down<k> sustain   <k>Drag a note<k> move   <k>Right click<k> remove   <k>Space<k> play   <k>Wheel<k> scroll\n'
			+
			'<k>Shift+Click/Drag<k> select   <k>${DesktopAPI.commandKey}+A/C/X/V<k> all/copy/cut/paste   <k>Del<k> delete   <k>Arrows<k> nudge   <k>${DesktopAPI.commandKey}+Z/Y<k> undo/redo\n'
			+
			'<k>Q/E<k> snap   <k>T<k> note type (<k>Shift+T<k> new)   <k>M<k> metronome   <k>H<k> hit sounds   <k>F<k> camera follow   <k>, .<k> speed   <k>1-4<k> panels\n'
			+ '<k>EVT column<k> events   <k>Tab<k> setup (stage, characters, speed, BPM)   <k>${DesktopAPI.commandKey}+S<k> save   <k>Back<k> leave',
			[
				new flixel.text.FlxText.FlxTextFormatMarkerPair(new flixel.text.FlxText.FlxTextFormat(EditorWidgets.ACCENT), '<k>')
			]);
		helpText.scrollFactor.set(0, 0);
		helpText.cameras = [camHud];
		add(helpText);

		toolCard = EditorWidgets.card(railX, MenuBar.HEIGHT + 56, railW, 38, camHud);
		add(toolCard);

		toolText = new flixel.text.FlxText(railX + 12, MenuBar.HEIGHT + 60, railW - 24, '', 12);
		toolText.setFormat(null, 12, 0xFFE4E4EE, LEFT, OUTLINE, FlxColor.BLACK);
		toolText.scrollFactor.set(0, 0);
		toolText.cameras = [camHud];
		add(toolText);

		var statusTop:Float = PREVIEW_TOP + Math.max(previewH, 0) + 48;
		statusText = new flixel.text.FlxText(railX, statusTop, railW, '', 13);
		statusText.setFormat(null, 13, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set(0, 0);
		statusText.cameras = [camHud];
		add(statusText);

		applyView();

		panel = new OptionPanel(railX, PREVIEW_TOP, railW, camHud);
		add(panel);

		menuBar = new MenuBar(buildMenus(), camHud);
		add(menuBar);

		refreshTools();

		if (isNewChart)
			startupNotes.unshift('New chart: ${DesktopAPI.commandKey}+S will create ' + ChartDefaults.newChartPath(songDir, chartDiff));
		showStartupNotes();
	}

	function prepareChart():Void {
		if (SONG == null)
			SONG = new SongConfig();

		if (SONG.songData == null) {
			var bpm:Float = SONG.bpmSong > 0 ? SONG.bpmSong : ChartDefaults.DEFAULT_BPM;
			SONG.songData = ChartDefaults.blankChart(songDir, bpm, SONG.stage ?? ChartDefaults.FALLBACK_STAGE);
		}

		isNewChart = !chartOnDisk();
		detectSaveTargets();

		for (fix in ChartDefaults.repair(SONG.songData, songDir))
			startupNotes.push(fix);

		SONG.songName = SONG.songData.meta.song;
		SONG.bpmSong = SONG.songData.meta.bpm;
		SONG.speed = SONG.songData.meta.speed;
		SONG.stage = SONG.songData.meta.stage ?? ChartDefaults.FALLBACK_STAGE;
		SONG.chars = SONG.songData.gameplay.chars;
	}

	function detectSaveTargets():Void {
		var raw:Dynamic = null;
		var chartPath = Library.findLib('game/songs/$songDir/charts/$chartDiff.json');
		if (chartPath != null && Paths.exists(chartPath))
			raw = FormatJson.readJson(chartPath);

		var events:Array<Dynamic> = raw?.gameplay?.events;
		var ownEvents:Bool = raw?.gameplay?.ownEvents == true || (events != null && events.length > 0);

		metaTarget = raw?.meta == null && hasDiffFile('meta') ? 'diff' : 'chart';
		eventsTarget = !ownEvents && hasDiffFile('events') ? 'diff' : 'chart';
	}

	function hasDiffFile(kind:String):Bool {
		var path = Library.findLib('game/songs/$songDir/$kind/$chartDiff.json');
		return path != null && Paths.exists(path);
	}

	function targetName(kind:String, target:String):String {
		return switch (target) {
			case 'diff': '$kind/$chartDiff.json';
			case 'song': '$kind.json (all diffs)';
			default: 'inside the chart';
		}
	}

	function cycleTarget(current:String, dir:Int):String {
		var index:Int = SAVE_TARGETS.indexOf(current);
		markDirty();
		return SAVE_TARGETS[(index + dir + SAVE_TARGETS.length) % SAVE_TARGETS.length];
	}

	static final NEW_CHART_QUESTIONS:Array<String> = [
		'Song folder name (letters, numbers, - and _)',
		'Difficulty (for example normal or hard)',
		'BPM of the song'
	];

	var newChartAnswers:Array<String> = ['', 'normal', '120'];

	function askNewChart(step:Int):Void {
		prompt.open('New chart ${step + 1}/${NEW_CHART_QUESTIONS.length} - ${NEW_CHART_QUESTIONS[step]}', newChartAnswers[step], function(text:String) {
			newChartAnswers[step] = text;
			if (step + 1 < NEW_CHART_QUESTIONS.length)
				askNewChart(step + 1);
			else
				applyNewChart();
		}, leaveEditor);
	}

	function applyNewChart():Void {
		var wantedDir:String = safeName(newChartAnswers[0], 'my-song');
		var wantedDiff:String = safeName(newChartAnswers[1], 'normal');

		var oldDir:String = songDir;
		var oldDiff:String = chartDiff;
		songDir = wantedDir;
		chartDiff = wantedDiff;
		if (chartOnDisk()) {
			songDir = oldDir;
			chartDiff = oldDiff;
			newChartAnswers[1] = '';
			setStatus('"$wantedDir/$wantedDiff" already exists. Choose another difficulty or folder name.', 0xFFFF5555);
			askNewChart(0);
			return;
		}

		SONG.songName = songDir;
		SONG.songData.meta.song = songDir;
		isNewChart = true;
		metaTarget = 'chart';
		eventsTarget = 'chart';

		var bpm:Float = Std.parseFloat(newChartAnswers[2]);
		applyBpm(Math.isNaN(bpm) || bpm <= 0 ? ChartDefaults.DEFAULT_BPM : bpm);

		setStatus('New chart: ${DesktopAPI.commandKey}+S will create ' + ChartDefaults.newChartPath(songDir, chartDiff), 0xFFFFCC33);
	}

	function safeName(text:String, fallback:String):String {
		var out:String = '';
		for (i in 0...text.length) {
			var c = text.charAt(i);
			if (c == ' ')
				c = '-';
			if (~/^[A-Za-z0-9_\-]$/.match(c))
				out += c;
		}
		return out == '' ? fallback : out;
	}

	function chartOnDisk():Bool {
		for (ext in ['json', 'osu']) {
			var path = Library.findLib('game/songs/$songDir/charts/$chartDiff.$ext');
			if (path != null && Paths.exists(path))
				return true;
		}
		return false;
	}

	function songLengthMs():Float {
		if (hasAudio && songAudio.inst != null && songAudio.inst.length > 0)
			return songAudio.inst.length;

		var last:Float = 0;
		for (n in SONG.songData.notes)
			last = Math.max(last, n.time + n.length);
		return Math.max(SILENT_MIN_MS, last + 30000);
	}

	function showStartupNotes():Void {
		if (startupNotes.length == 0 || statusText == null)
			return;

		for (note in startupNotes)
			trace('GameplayEditor: $note');

		var shown = startupNotes.slice(0, 3);
		if (startupNotes.length > 3)
			shown.push('(${startupNotes.length - 3} more in the terminal)');

		statusText.text = shown.join('\n');
		statusText.color = 0xFFFFCC33;
		startupNotes = [];
	}

	function showFatal(e:Dynamic):Void {
		trace('GameplayEditor: could not open the editor: $e');

		var message = new flixel.text.FlxText(40, 120, FlxG.width - 80, 'The editor could not open this chart:\n$e\n\nPress back to return to the menu.', 20);
		message.setFormat(null, 20, 0xFFFF5555, LEFT, OUTLINE, FlxColor.BLACK);
		message.scrollFactor.set(0, 0);
		message.cameras = [camHud];
		add(message);
	}

	function buildColumns():Void {
		var offset:Int = 0;
		var notes = SONG.songData != null ? SONG.songData.notes : [];

		for (c in SONG.chars) {
			var lanes:Int = 4;
			for (n in notes) {
				if (n.char == c.id && n.lane + 1 > lanes)
					lanes = n.lane + 1;
			}

			charColumnOffset.set(c.id, offset);
			columnLabels.push({
				id: c.id,
				text: c.name ?? c.id,
				role: c.role ?? '',
				column: offset,
				lanes: lanes
			});
			for (lane in 0...lanes)
				columnOwners.push({char: c.id, lane: lane});
			offset += lanes;
		}

		COLUMNS = Std.int(Math.max(offset, 4));
	}

	function columnLimit(charId:String):Int {
		for (l in columnLabels) {
			if (l.id == charId)
				return l.lanes;
		}
		return 0;
	}

	function buildGrid(totalMs:Float):Void {
		var gridWidth:Int = (COLUMNS + 1) * GRID_SIZE;
		var chunkHeight:Int = CHUNK_ROWS * GRID_SIZE;

		var bmp = FlxGridOverlay.createGrid(GRID_SIZE, GRID_SIZE, gridWidth, chunkHeight, true, 0xFF2C2C2C, 0xFF1F1F1F);

		for (row in 0...CHUNK_ROWS) {
			if (row % 4 != 0)
				continue;
			var measure = row % 16 == 0;
			bmp.fillRect(new openfl.geom.Rectangle(0, row * GRID_SIZE, gridWidth, measure ? 2 : 1), measure ? 0xFF7C8793 : 0xFF555555);
		}

		for (label in columnLabels) {
			if (label.column > 0)
				bmp.fillRect(new openfl.geom.Rectangle(label.column * GRID_SIZE - 1, 0, 2, chunkHeight), 0xFFFF0000);
		}
		bmp.fillRect(new openfl.geom.Rectangle(COLUMNS * GRID_SIZE - 1, 0, 2, chunkHeight), 0xFFFF0000);

		var oldIndex:Int = gridChunks != null ? members.indexOf(gridChunks) : -1;
		if (gridChunks != null) {
			remove(gridChunks, true);
			gridChunks.destroy();
		}

		gridChunks = new flixel.group.FlxGroup();
		gridChunks.active = false;
		if (oldIndex >= 0)
			insert(oldIndex, gridChunks);
		else
			add(gridChunks);

		var totalRows:Int = Math.ceil(timeRow(totalMs)) + 1;
		var chunks:Int = Math.ceil(totalRows / CHUNK_ROWS);
		totalSteps = chunks * CHUNK_ROWS;

		for (i in 0...chunks) {
			var chunk = new FlxSprite(GRID_X, i * chunkHeight);
			chunk.loadGraphic(bmp);
			chunk.active = false;
			gridChunks.add(chunk);
		}
	}

	function buildNotes():Void {
		noteGroup = new flixel.group.FlxGroup();
		noteGroup.active = false;
		add(noteGroup);

		if (SONG.songData == null)
			return;

		var size:Int = GRID_SIZE - 4;
		for (color in NOTE_COLORS) {
			var bmp = new openfl.display.BitmapData(size, size, true, 0xFF000000);
			bmp.fillRect(new openfl.geom.Rectangle(2, 2, size - 4, size - 4), color);
			noteBitmaps.push(bmp);
		}

		loadArrowTemplates();

		for (n in SONG.songData.notes)
			addNoteSprites(n);
	}

	function loadArrowTemplates():Void {
		for (c in SONG.chars) {
			var skin:String = c.strums?.noteSkin ?? SONG.noteSkin;
			charSkins.set(c.id, skin);

			if (arrowTemplates.exists(skin))
				continue;

			try {
				var skinData:core.schema.data.game.objects.NoteSkinData = NoteSkinLoader.read(skin, 'strumnotes');
				if (skinData == null)
					continue;

				var lanes:Array<funkinIE.game.objects.sprites.notes.Note> = [];
				for (lane in 0...(skinData.keys ?? 4))
					lanes.push(new funkinIE.game.objects.sprites.notes.Note(0, skinData.keys ?? 4, 0, 0, skinData, skin, lane));

				arrowTemplates.set(skin, lanes);
			} catch (e:Dynamic) {
				Console.log('GameplayEditor: could not load note skin "$skin", using squares instead: $e', true);
			}
		}
	}

	function makeArrow(n:core.schema.data.song.SongData.NoteData, cellX:Float, cellY:Float):FlxSprite {
		var templates = arrowTemplates.get(charSkins.get(n.char));
		if (templates == null || templates.length == 0)
			return null;

		var lane:Int = ((n.lane % templates.length) + templates.length) % templates.length;
		var tpl = templates[lane];
		if (tpl == null || tpl.frames == null)
			return null;

		var arrow = new FlxSprite();
		// grid arrows never animate, so just reuse the template frame -JloorDev
		arrow.frames = tpl.frames;
		arrow.frame = tpl.frame;
		arrow.shader = tpl.shader;

		if (arrow.frameWidth <= 0 || arrow.frameHeight <= 0) {
			arrow.destroy();
			return null;
		}
		var fit:Float = (GRID_SIZE - 2) / Math.max(arrow.frameWidth, arrow.frameHeight);
		arrow.scale.set(fit, fit);
		arrow.updateHitbox();
		arrow.setPosition(cellX + (GRID_SIZE - arrow.width) * 0.5, cellY + (GRID_SIZE - arrow.height) * 0.5);
		return arrow;
	}

	function addNoteSprites(n:core.schema.data.song.SongData.NoteData):NoteEntry {
		if (n == null || n.char == null || !charColumnOffset.exists(n.char))
			return null;
		if (n.lane < 0 || n.lane >= columnLimit(n.char))
			return null;

		var entry:NoteEntry = {
			data: n,
			head: null,
			tail: null,
			mark: null,
			typeMark: null
		};
		createSprites(entry);
		noteEntries.push(entry);
		return entry;
	}

	inline function snapRows():Float
		return 16 / SNAPS[snapIndex];

	inline function snapRow(worldY:Float):Float
		return Math.floor(worldY / GRID_SIZE / snapRows() + 0.0001) * snapRows();

	inline function rowTime(row:Float):Float
		return bpmMap.timeAt(row);

	inline function timeRow(ms:Float):Float
		return bpmMap.stepAt(ms);

	// rebuilds the tempo map when the base BPM or a "Change BPM" event changed, and lays everything out again -JloorDev
	function syncBpmMap(force:Bool = false):Void {
		var bpm:Float = SONG.songData.meta.bpm;
		var events = SONG.songData.gameplay.events ?? [];
		var changes = [
			for (e in events)
				if (e.name == 'Change BPM') '${e.time}:${Reflect.field(e.arguments, "bpm")}'
		];
		var key = '$bpm|${changes.join(",")}';
		if (!force && key == bpmMapKey)
			return;
		bpmMapKey = key;
		bpmMap = new core.rhythm.BpmMap(bpm, events);
		tracker.map = bpmMap;

		if (gridChunks == null)
			return;
		buildGrid(songLength);
		for (e in noteEntries) {
			placeEntry(e);
			updateTail(e);
		}
		refreshEventMarks();
	}

	inline function cellX(n:core.schema.data.song.SongData.NoteData):Float
		return GRID_X + (charColumnOffset.get(n.char) + n.lane) * GRID_SIZE;

	inline function cellY(n:core.schema.data.song.SongData.NoteData):Float
		return timeRow(n.time) * GRID_SIZE;

	function createSprites(entry:NoteEntry):Void {
		var n = entry.data;
		var x:Float = cellX(n);
		var y:Float = cellY(n);
		var bitmap = noteBitmaps[((n.lane % NOTE_COLORS.length) + NOTE_COLORS.length) % NOTE_COLORS.length];

		var tail = new FlxSprite(x + GRID_SIZE * 0.35, y + GRID_SIZE * 0.5);
		tail.loadGraphic(bitmap, false, 0, 0, true);
		tail.alpha = 0.7;
		tail.active = false;
		noteGroup.add(tail);

		var head = makeArrow(n, x, y);
		if (head == null) {
			head = new FlxSprite(x + 2, y + 2);
			head.loadGraphic(bitmap);
		}
		head.active = false;
		noteGroup.add(head);

		entry.head = head;
		entry.tail = tail;
		updateTail(entry);
		refreshTypeMark(entry);

		if (entry.isSelected == true)
			showMark(entry);
	}

	function destroySprites(entry:NoteEntry):Void {
		for (spr in [entry.head, entry.tail, entry.mark, entry.typeMark]) {
			if (spr == null)
				continue;
			noteGroup.remove(spr, true);
			spr.destroy();
		}
		entry.head = null;
		entry.tail = null;
		entry.mark = null;
		entry.typeMark = null;
	}

	// remove() is O(n) per sprite, so I rebuild the group once for bulk deletes -JloorDev
	function purgeSprites(entries:Array<NoteEntry>):Void {
		var doomed:Map<flixel.FlxBasic, Bool> = new Map();
		for (e in entries) {
			for (spr in [e.head, e.tail, e.mark, e.typeMark])
				if (spr != null)
					doomed.set(spr, true);
			e.head = null;
			e.tail = null;
			e.mark = null;
			e.typeMark = null;
		}
		var keep = [for (m in noteGroup.members) if (m != null && !doomed.exists(m)) m];
		noteGroup.clear();
		for (m in keep)
			noteGroup.add(m);
		for (spr in doomed.keys())
			spr.destroy();
	}

	function wipeGroup(group:flixel.group.FlxGroup):Void {
		var old = group.members.copy();
		group.clear();
		for (m in old)
			if (m != null)
				m.destroy();
	}

	function placeEntry(entry:NoteEntry):Void {
		var x:Float = cellX(entry.data);
		var y:Float = cellY(entry.data);

		entry.head.setPosition(x + (GRID_SIZE - entry.head.width) * 0.5, y + (GRID_SIZE - entry.head.height) * 0.5);
		entry.tail.setPosition(x + GRID_SIZE * 0.35, y + GRID_SIZE * 0.5);
		if (entry.mark != null)
			entry.mark.setPosition(x, y);
		refreshTypeMark(entry);
	}

	function updateTail(entry:NoteEntry):Void {
		var len:Float = entry.data.length;
		entry.tail.visible = len > 0;
		if (len <= 0)
			return;

		var rows = timeRow(entry.data.time + len) - timeRow(entry.data.time);
		entry.tail.setGraphicSize(Std.int(GRID_SIZE * 0.3), Std.int(Math.max(1, rows * GRID_SIZE)));
		entry.tail.updateHitbox();
	}

	function copyEvent(e:core.schema.data.song.SongData.EventsData):core.schema.data.song.SongData.EventsData {
		var a:Dynamic = e.arguments;
		var args:Dynamic = null;
		if (a != null)
			args = Std.isOfType(a, Array) ? (cast a : Array<Dynamic>).copy() : Reflect.copy(a);
		return {name: e.name, time: e.time, arguments: args};
	}

	function snapshot():ChartSnapshot {
		return {
			notes: [for (n in SONG.songData.notes) Reflect.copy(n)],
			events: [for (e in SONG.songData.gameplay.events) copyEvent(e)]
		};
	}

	function pushUndo(?snap:ChartSnapshot):Void {
		previewDirty = true;
		undoStack.push(snap != null ? snap : snapshot());
		if (undoStack.length > MAX_UNDO)
			undoStack.shift();
		redoStack = [];
	}

	function restoreSnapshot(snap:ChartSnapshot):Void {
		closePanel();
		clearSelection();

		wipeGroup(noteGroup);
		noteEntries = [];

		wipeGroup(eventGroup);
		eventEntries = [];

		SONG.songData.notes = [for (n in snap.notes) Reflect.copy(n)];
		for (n in SONG.songData.notes)
			addNoteSprites(n);

		SONG.songData.gameplay.events = [for (e in snap.events) copyEvent(e)];
		for (e in SONG.songData.gameplay.events)
			addEventSprite(e);

		prepareSinging();
		markDirty();
	}

	function undo():Void {
		if (undoStack.length == 0) {
			setStatus('Nothing to undo.', 0xFFDDDDDD);
			return;
		}
		redoStack.push(snapshot());
		restoreSnapshot(undoStack.pop());
		setStatus('Undo (${undoStack.length} left)', 0xFFDDDDDD);
	}

	function redo():Void {
		if (redoStack.length == 0) {
			setStatus('Nothing to redo.', 0xFFDDDDDD);
			return;
		}
		undoStack.push(snapshot());
		restoreSnapshot(redoStack.pop());
		setStatus('Redo (${redoStack.length} left)', 0xFFDDDDDD);
	}

	function removeEntry(entry:NoteEntry, refresh:Bool = true):Void {
		if (entry.isSelected == true)
			selected.remove(entry);
		entry.isSelected = false;
		SONG.songData.notes.remove(entry.data);
		noteEntries.remove(entry);
		destroySprites(entry);

		if (refresh)
			prepareSinging();
	}

	function showMark(entry:NoteEntry):Void {
		var x:Float = cellX(entry.data);
		var y:Float = cellY(entry.data);

		if (entry.mark == null) {
			entry.mark = new FlxSprite().makeGraphic(GRID_SIZE, GRID_SIZE, 0x66FFFF00);
			entry.mark.active = false;
			noteGroup.add(entry.mark);
		}

		entry.mark.setPosition(x, y);
		entry.mark.visible = true;
	}

	function selectEntry(entry:NoteEntry):Void {
		if (entry.isSelected == true)
			return;
		entry.isSelected = true;
		selected.push(entry);
		showMark(entry);
	}

	function deselectEntry(entry:NoteEntry):Void {
		if (entry.isSelected != true)
			return;
		entry.isSelected = false;
		selected.remove(entry);
		if (entry.mark != null)
			entry.mark.visible = false;
	}

	function clearSelection():Void {
		for (e in selected) {
			e.isSelected = false;
			if (e.mark != null)
				e.mark.visible = false;
		}
		selected = [];
	}

	function selectAll():Void {
		for (e in noteEntries)
			selectEntry(e);
	}

	function deleteSelected():Void {
		if (selected.length == 0)
			return;

		pushUndo();
		var doomed = selected;
		clearSelection();
		var gone:Map<core.schema.data.song.SongData.NoteData, Bool> = [for (e in doomed) e.data => true];
		SONG.songData.notes = [for (n in SONG.songData.notes) if (!gone.exists(n)) n];
		noteEntries = [for (e in noteEntries) if (!gone.exists(e.data)) e];
		purgeSprites(doomed);

		prepareSinging();
		markDirty();
		MasterAudio.playSFX(Paths.sound('menus/cancelMenu'), 0.5);
	}

	function updateBoxSelection(x0:Float, y0:Float, x1:Float, y1:Float):Void {
		var left:Float = Math.min(x0, x1);
		var right:Float = Math.max(x0, x1);
		var top:Float = Math.min(y0, y1);
		var bottom:Float = Math.max(y0, y1);

		boxSprite.setPosition(left, top);
		boxSprite.setGraphicSize(Std.int(Math.max(1, right - left)), Std.int(Math.max(1, bottom - top)));
		boxSprite.updateHitbox();

		clearSelection();
		for (e in boxBase)
			selectEntry(e);

		for (e in noteEntries) {
			var x:Float = cellX(e.data);
			var y:Float = cellY(e.data);

			if (x < right && x + GRID_SIZE > left && y < bottom && y + GRID_SIZE > top)
				selectEntry(e);
		}
	}

	function startMove(column:Int, row:Float):Void {
		moveSnapshot = snapshot();
		moveOrigins = [
			for (e in selected)
				{
					entry: e,
					col: charColumnOffset.get(e.data.char) + e.data.lane,
					time: e.data.time
				}
		];
		moveAnchorCol = column;
		moveAnchorRow = row;
		moveDeltaCol = 0;
		moveDeltaRows = 0;
	}

	function applyMove(dcol:Int, drows:Float):Void {
		var minCol:Int = 999999;
		var maxCol:Int = -1;
		var minRow:Float = 1e9;
		var maxEndRow:Float = -1;

		for (o in moveOrigins) {
			minCol = Std.int(Math.min(minCol, o.col));
			maxCol = Std.int(Math.max(maxCol, o.col));
			minRow = Math.min(minRow, timeRow(o.time));
			maxEndRow = Math.max(maxEndRow, timeRow(o.time + o.entry.data.length));
		}

		dcol = Std.int(Math.max(-minCol, Math.min(dcol, columnOwners.length - 1 - maxCol)));
		drows = Math.max(-minRow, Math.min(drows, totalSteps - 1 - maxEndRow));

		if (dcol == moveDeltaCol && Math.abs(drows - moveDeltaRows) < 0.0001)
			return;

		var columnChanged:Bool = dcol != moveDeltaCol;
		moveDeltaCol = dcol;
		moveDeltaRows = drows;

		for (o in moveOrigins) {
			var owner = columnOwners[o.col + dcol];
			o.entry.data.char = owner.char;
			o.entry.data.lane = owner.lane;
			o.entry.data.time = rowTime(timeRow(o.time) + drows);

			if (columnChanged) {
				destroySprites(o.entry);
				createSprites(o.entry);
			} else
				placeEntry(o.entry);
		}
	}

	function finishMove():Void {
		var moved:Bool = moveDeltaCol != 0 || Math.abs(moveDeltaRows) > 0.0001;
		moveOrigins = null;

		if (moved) {
			pushUndo(moveSnapshot);
			prepareSinging();
			markDirty();
		}
		moveSnapshot = null;
	}

	function nudgeSelection(dcol:Int, drows:Float):Void {
		startMove(0, 0);
		applyMove(dcol, drows);
		finishMove();
	}

	function findEntry(column:Int, worldY:Float, includeBody:Bool):NoteEntry {
		var owner = columnOwners[column];
		var mouseMs:Float = rowTime(worldY / GRID_SIZE);

		var best:NoteEntry = null;
		var bestDistance:Float = 1e9;
		for (e in noteEntries) {
			if (e.data.char != owner.char || e.data.lane != owner.lane)
				continue;

			var top:Float = cellY(e.data);
			if (worldY >= top && worldY < top + GRID_SIZE) {
				var distance:Float = Math.abs(worldY - (top + GRID_SIZE * 0.5));
				if (distance < bestDistance) {
					best = e;
					bestDistance = distance;
				}
			}
		}
		if (best != null)
			return best;

		if (includeBody) {
			for (e in noteEntries) {
				if (e.data.char != owner.char || e.data.lane != owner.lane)
					continue;

				var len:Float = e.data.length;
				if (len > 0 && mouseMs >= e.data.time && mouseMs <= e.data.time + len)
					return e;
			}
		}

		return null;
	}

	function updateEditing():Void {
		var p = FlxG.mouse.getWorldPosition(camEditor, mousePoint);
		var column:Int = Math.floor((p.x - GRID_X) / GRID_SIZE);
		var step:Int = Math.floor(p.y / GRID_SIZE);
		var row:Float = snapRow(p.y);
		var inRows:Bool = step >= 0 && step < totalSteps;
		var inGrid:Bool = column >= 0 && column < columnOwners.length && inRows;
		var inEvents:Bool = column == columnOwners.length && inRows;

		if (SONG.songData == null)
			return;

		if (dragEntry == null && moveOrigins == null && !boxActive) {
			var modifier:Bool = FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS;

			if (modifier) {
				if (FlxG.keys.justPressed.A)
					selectAll();

				if (FlxG.keys.justPressed.C)
					copySelection();

				if (FlxG.keys.justPressed.X) {
					copySelection();
					deleteSelected();
					return;
				}

				if (FlxG.keys.justPressed.V) {
					pasteClipboard();
					return;
				}

				if (FlxG.keys.justPressed.Z) {
					if (FlxG.keys.pressed.SHIFT)
						redo();
					else
						undo();
					return;
				}

				if (FlxG.keys.justPressed.Y) {
					redo();
					return;
				}
			} else if (FlxG.keys.justPressed.T) {
				if (FlxG.keys.pressed.SHIFT)
					askNewType();
				else
					cycleType(1);
			}

			if (selected.length > 0) {
				if (FlxG.keys.justPressed.DELETE || FlxG.keys.justPressed.BACKSPACE) {
					deleteSelected();
					return;
				}

				if (FlxG.keys.justPressed.UP)
					nudgeSelection(0, -snapRows());
				if (FlxG.keys.justPressed.DOWN)
					nudgeSelection(0, snapRows());
				if (FlxG.keys.justPressed.LEFT)
					nudgeSelection(-1, 0);
				if (FlxG.keys.justPressed.RIGHT)
					nudgeSelection(1, 0);
			}
		}

		if (dragEntry != null) {
			if (FlxG.mouse.pressed) {
				var rows:Float = Math.max(0, Math.min(row, totalSteps - 1) - dragStartRow);
				dragEntry.data.length = rowTime(dragStartRow + rows) - rowTime(dragStartRow);
				updateTail(dragEntry);
			}

			if (FlxG.mouse.justReleased) {
				dragEntry = null;
				prepareSinging();
				markDirty();
			}

			hoverBox.visible = false;
			return;
		}

		if (moveOrigins != null) {
			if (FlxG.mouse.pressed)
				applyMove(column - moveAnchorCol, row - moveAnchorRow);

			if (FlxG.mouse.justReleased)
				finishMove();

			hoverBox.visible = false;
			return;
		}

		if (boxActive) {
			if (FlxG.mouse.pressed)
				updateBoxSelection(boxStartX, boxStartY, p.x, p.y);

			if (FlxG.mouse.justReleased) {
				boxActive = false;
				boxSprite.visible = false;
			}

			hoverBox.visible = false;
			return;
		}

		if (inEvents) {
			showHover(column, row);

			if (FlxG.mouse.justPressedRight) {
				var found = findEvent(p.y);
				if (found != null) {
					pushUndo();
					removeEvent(found);
					markDirty();
					MasterAudio.playSFX(Paths.sound('menus/cancelMenu'), 0.5);
				}
				return;
			}

			if (FlxG.mouse.justPressed) {
				var found = findEvent(p.y);
				if (found == null) {
					pushUndo();
					found = createEvent(row);
					markDirty();
					MasterAudio.playSFX(Paths.sound('menus/scrollMenu'), 0.6);
				}
				openEventPanel(found);
			}
			return;
		}

		hoverBox.visible = inGrid;
		if (!inGrid)
			return;

		showHover(column, row);

		if (FlxG.mouse.justPressedRight) {
			var found = findEntry(column, p.y, true);
			if (found != null) {
				if (found.isSelected == true && selected.length > 1) {
					deleteSelected();
				} else {
					pushUndo();
					removeEntry(found);
					markDirty();
					MasterAudio.playSFX(Paths.sound('menus/cancelMenu'), 0.5);
				}
			}
			return;
		}

		if (!FlxG.mouse.justPressed)
			return;

		var existing = findEntry(column, p.y, false);

		if (FlxG.keys.pressed.SHIFT) {
			if (existing != null) {
				if (existing.isSelected == true)
					deselectEntry(existing);
				else
					selectEntry(existing);
			} else {
				boxActive = true;
				boxStartX = p.x;
				boxStartY = p.y;
				boxBase = selected.copy();
				boxSprite.visible = true;
				updateBoxSelection(p.x, p.y, p.x, p.y);
			}
			return;
		}

		if (existing != null) {
			if (existing.isSelected != true) {
				clearSelection();
				selectEntry(existing);
			}
			startMove(column, row);
			return;
		}

		clearSelection();

		var owner = columnOwners[column];
		var note:core.schema.data.song.SongData.NoteData = {
			char: owner.char,
			lane: owner.lane,
			time: rowTime(row),
			type: noteType,
			length: 0
		};

		pushUndo();
		SONG.songData.notes.push(note);
		dragEntry = addNoteSprites(note);
		dragStartRow = row;
		prepareSinging();
		markDirty();
		MasterAudio.playSFX(Paths.sound('menus/scrollMenu'), 0.6);
	}

	function showHover(column:Int, row:Float):Void {
		hoverBox.visible = true;
		hoverBox.setGraphicSize(GRID_SIZE, Std.int(Math.max(2, snapRows() * GRID_SIZE)));
		hoverBox.updateHitbox();
		hoverBox.setPosition(GRID_X + column * GRID_SIZE, row * GRID_SIZE);
	}

	function layoutRail():Void {
		var freeX:Float = GRID_X + (COLUMNS + 1) * GRID_SIZE + 20;
		var freeW:Float = FlxG.width - freeX;
		railW = Std.int(freeW * PREVIEW_SCALE);
		railX = Std.int(freeX + (freeW - railW) * 0.5);
	}

	function buildGameplayView():Void {
		layoutRail();
		var viewW:Int = railW;
		var viewH:Int = Std.int(viewW * FlxG.height / FlxG.width);
		var viewX:Int = Std.int(railX);
		var viewY:Int = Std.int(Math.max(0, Math.min(PREVIEW_TOP, FlxG.height - viewH)));

		previewW = viewW;
		previewH = viewH;

		camGameplay = new Camera(viewX, viewY, viewW, viewH);
		camGameplay.bgColor = 0xFF000000;
		FlxG.cameras.add(camGameplay, false);

		camSubtitles = new Camera(viewX, viewY, viewW, viewH);
		camSubtitles.bgColor.alpha = 0;
		camSubtitles.zoom = Math.min(viewW / FlxG.width, viewH / FlxG.height);
		camSubtitles.scroll.set(FlxG.width * 0.5 - viewW * 0.5, FlxG.height * 0.5 - viewH * 0.5);
		FlxG.cameras.add(camSubtitles, false);

		FlxG.cameras.remove(camHud, false);
		FlxG.cameras.add(camHud, false);

		director = new PreviewEvents(c -> {
			assignCamera(c, camGameplay);
			for (layer in c.layers)
				layer.cameras = [camGameplay];
			if (stage != null) {
				stage.applyCharProps(c, c.id);
				var camPos = stage.charProps.get(c.id)?.camPos;
				if (camPos != null) {
					c.cameraOffset.x += camPos[0];
					c.cameraOffset.y += camPos[1];
				}
			}

			c.dance();
		});

		previewSubtitle = new Subtitle();
		previewSubtitle.scrollFactor.set(1, 1);
		previewSubtitle.cameras = [camSubtitles];
		add(previewSubtitle);
		director.subtitle = previewSubtitle;

		for (part in EditorWidgets.frame(viewX, viewY, viewW, viewH, 2, EditorWidgets.CARD_BORDER, camHud))
			add(part);

		previewLabel = new flixel.text.FlxText(viewX, viewY + viewH + 8, viewW, '', 12);
		previewLabel.setFormat(null, 12, 0xFFC8C8D8, LEFT, OUTLINE, FlxColor.BLACK);
		previewLabel.scrollFactor.set(0, 0);
		previewLabel.cameras = [camHud];
		add(previewLabel);

		buildStage();
	}

	function resyncPreview():Void {
		if (director == null || chars == null)
			return;
		director.reset(SONG.songData?.gameplay?.events ?? [], RhythmCore.songPosition);
	}

	function buildStage():Void {
		var viewW:Int = previewW;
		var viewH:Int = previewH;

		try {
			var stageName:String = SONG.stage;
			if (stageName == null || !Paths.exists(Library.findLib('game/stages/$stageName/$stageName.json')))
				stageName = ChartDefaults.FALLBACK_STAGE;

			stage = new funkinIE.game.objects.sprites.Stage(stageName);
			add(stage);

			if (!stage.members.contains(stage.charLayer))
				stage.add(stage.charLayer);

			chars = new funkinIE.game.controllers.CharacterController();
			stage.charLayer.add(chars);

			for (data in SONG.chars) {
				chars.loadCharacter(data.id, data.name, data.role, stage.charLayer, null);
				stage.applyCharProps(chars.get(data.id), data.id);
			}

			chars.danceAll();

			assignCamera(stage, camGameplay);

			var fit:Float = Math.min(viewW / FlxG.width, viewH / FlxG.height);
			camGameplay.zoom = stage.defaultZoom * fit;

			var gf:funkinIE.game.objects.sprites.Character = null;
			var gfId:String = null;
			for (data in SONG.chars) {
				if (funkinIE.game.controllers.CharacterController.namesGf.contains(data.role)) {
					gf = cast(chars.get(data.id), funkinIE.game.objects.sprites.Character);
					gfId = data.id;
					break;
				}
			}

			if (gf != null) {
				var pos = gf.getCamPosition();

				var stageProps = stage.charProps.get(gfId);
				if (stageProps?.camPos != null) {
					pos.x += stageProps.camPos[0];
					pos.y += stageProps.camPos[1];
				}

				camGameplay.scroll.set(pos.x - viewW * 0.5, pos.y - viewH * 0.5);
			} else {
				var sumX:Float = 0;
				var sumY:Float = 0;
				var count:Int = 0;
				for (data in SONG.chars) {
					var char = cast(chars.get(data.id), funkinIE.game.objects.sprites.Character);
					if (char == null)
						continue;
					var mid = char.getMidpoint();
					sumX += mid.x;
					sumY += mid.y;
					count++;
					mid.put();
				}

				if (count > 0)
					camGameplay.scroll.set(sumX / count - viewW * 0.5, sumY / count - viewH * 0.5);
			}

			if (director != null) {
				director.attach(camGameplay, chars, SONG.chars, SONG.songData?.meta?.speed ?? 1, SONG.songData?.meta?.bpm ?? 120);
				resyncPreview();
			}
		} catch (e:Dynamic) {
			Console.log('GameplayEditor: could not build the stage preview: $e', true);
			startupNotes.push('The stage preview could not be built: $e');
		}
	}

	function reloadPreview():Void {
		safe('gameplay preview', () -> {
			if (stage != null) {
				remove(stage, true);
				stage.destroy();
			}
			stage = null;
			chars = null;

			if (headerGroup != null) {
				remove(headerGroup, true);
				headerGroup.destroy();
				headerGroup = null;
			}

			buildStage();
			buildHeaders();
		});
		showStartupNotes();
	}

	function prepareSinging():Void {
		if (SONG.songData == null)
			return;

		SONG.songData.notes.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
		sortedNotes = SONG.songData.notes.copy();
		sustainNotes = sortedNotes.filter(n -> n.length > 0);
		seekNotes();
	}

	function seekNotes():Void {
		noteIndex = 0;
		while (noteIndex < sortedNotes.length && sortedNotes[noteIndex].time < RhythmCore.songPosition)
			noteIndex++;

		resyncPreview();
	}

	function singNote(n:core.schema.data.song.SongData.NoteData):Void {
		if (chars == null)
			return;

		var char = cast(chars.get(n.char), funkinIE.game.objects.sprites.Character);
		if (char == null)
			return;

		var anim = funkinIE.game.objects.sprites.Character.getCharAnim(n.lane);
		if (!char.existsAnim(anim))
			return;

		if (director != null)
			director.noteSung(char);

		char.playAnim(anim, true);
		char.singCountTime = 0;
		char.isSing = true;
		char.isMiss = false;
	}

	function updateSinging():Void {
		var pos:Float = RhythmCore.songPosition;

		var hit:Bool = false;
		while (noteIndex < sortedNotes.length && sortedNotes[noteIndex].time <= pos) {
			singNote(sortedNotes[noteIndex]);
			noteIndex++;
			hit = true;
		}

		if (hit && hitsounds)
			MasterAudio.playSFX(Paths.sound('game/general/sounds/hitsounds/hit-1'), 0.6);

		for (n in sustainNotes) {
			if (pos < n.time || pos > n.time + n.length)
				continue;

			var char = chars != null ? cast(chars.get(n.char), funkinIE.game.objects.sprites.Character) : null;
			if (char != null) {
				char.singCountTime = 0;
				char.isSing = true;
			}
		}
	}

	override public function beatHit(beat:Float):Void {
		super.beatHit(beat);

		if (!isPlaying)
			return;

		if (chars != null)
			chars.danceAll();

		if (stage != null)
			stage.onBeatHit(beat);

		if (metronome)
			MasterAudio.playSFX(Paths.sound('menus/editors/ge/metronome' + FlxG.random.int(1, 2)), 0.5);
	}

	function assignCamera(obj:flixel.FlxBasic, cam:core.graphics.Camera):Void {
		if (obj == null)
			return;

		obj.cameras = [cam];

		if (Std.isOfType(obj, flixel.group.FlxGroup.FlxTypedGroup)) {
			var group:flixel.group.FlxGroup = cast obj;
			for (member in group.members)
				assignCamera(member, cam);
		}
	}

	function buildHeaders():Void {
		headerGroup = new flixel.group.FlxGroup();

		var panelIndex:Int = panel != null ? members.indexOf(panel) : -1;
		if (panelIndex >= 0)
			insert(panelIndex, headerGroup);
		else
			add(headerGroup);

		for (i in 0...columnLabels.length) {
			var label = columnLabels[i];
			var width:Int = label.lanes * GRID_SIZE;
			var x:Float = GRID_X + label.column * GRID_SIZE;

			var strip = new FlxSprite(x, MenuBar.HEIGHT).makeGraphic(width, HEADER_H, HEADER_COLOR);
			strip.scrollFactor.set(0, 0);
			strip.cameras = [camHud];
			headerGroup.add(strip);

			var lines:Array<Float> = i == columnLabels.length - 1 ? [x - 1, x + width - 1] : [x - 1];
			for (lineX in lines) {
				var line = new FlxSprite(lineX, MenuBar.HEIGHT).makeGraphic(2, HEADER_H, HEADER_LINE_COLOR);
				line.scrollFactor.set(0, 0);
				line.cameras = [camHud];
				headerGroup.add(line);
			}

			var isPlayer:Bool = funkinIE.game.controllers.CharacterController.namesPlayer.contains(label.role);

			var charObj = chars != null ? cast(chars.get(label.id), funkinIE.game.objects.sprites.Character) : null;
			if (charObj != null) {
				try {
					var icon = new Icon(isPlayer, charObj.characterData, charObj.curCharacter);
					var fit:Float = ICON_SIZE / Math.max(1, icon.frameHeight);
					icon.scale.set(fit, fit);
					icon.updateHitbox();
					icon.setPosition(x + (width - icon.width) * 0.5, MenuBar.HEIGHT + 2);
					icon.scrollFactor.set(0, 0);
					icon.active = false;
					icon.cameras = [camHud];
					headerGroup.add(icon);
				} catch (e:Dynamic) {
					Console.log('GameplayEditor: no icon for "${label.id}": $e', true);
				}
			}

			var skinName:String = SONG.noteSkin;
			for (c in SONG.chars)
				if (c.id == label.id && c.strums?.noteSkin != null && c.strums.noteSkin != '')
					skinName = c.strums.noteSkin;
			var roleTxt = new flixel.text.FlxText(x, MenuBar.HEIGHT + ICON_SIZE, width, roleName(label.role) + ' · ' + skinName, 9);
			roleTxt.setFormat(null, 9, 0xFFBBBBCC, CENTER, OUTLINE, FlxColor.BLACK);
			roleTxt.scrollFactor.set(0, 0);
			roleTxt.cameras = [camHud];
			headerGroup.add(roleTxt);

			var shownName:String = label.id;
			for (c in SONG.chars) {
				if (c.id == label.id)
					shownName = c.name ?? c.id;
			}
			var maxChars:Int = Std.int(Math.max(4, width / 8));
			if (shownName.length > maxChars)
				shownName = shownName.substr(0, maxChars - 1) + '.';

			var nameTxt = new flixel.text.FlxText(x, MenuBar.HEIGHT + ICON_SIZE + 12, width, shownName, 13);
			nameTxt.setFormat(null, 13, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
			nameTxt.scrollFactor.set(0, 0);
			nameTxt.cameras = [camHud];
			headerGroup.add(nameTxt);
		}

		var eventX:Float = GRID_X + COLUMNS * GRID_SIZE;
		var eventStrip = new FlxSprite(eventX, MenuBar.HEIGHT).makeGraphic(GRID_SIZE, HEADER_H, HEADER_COLOR);
		eventStrip.scrollFactor.set(0, 0);
		eventStrip.cameras = [camHud];
		headerGroup.add(eventStrip);

		var eventLine = new FlxSprite(eventX + GRID_SIZE - 1, MenuBar.HEIGHT).makeGraphic(2, HEADER_H, HEADER_LINE_COLOR);
		eventLine.scrollFactor.set(0, 0);
		eventLine.cameras = [camHud];
		headerGroup.add(eventLine);

		var eventTxt = new flixel.text.FlxText(eventX - 16, MenuBar.HEIGHT + ICON_SIZE + 10, GRID_SIZE + 32, 'EVT', 10);
		eventTxt.setFormat(null, 10, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		eventTxt.scrollFactor.set(0, 0);
		eventTxt.cameras = [camHud];
		headerGroup.add(eventTxt);
	}

	function roleName(role:String):String {
		if (funkinIE.game.controllers.CharacterController.namesPlayer.contains(role))
			return 'PLAYER';
		if (funkinIE.game.controllers.CharacterController.namesOpponent.contains(role))
			return 'OPPONENT';
		if (funkinIE.game.controllers.CharacterController.namesGf.contains(role))
			return 'GIRLFRIEND';
		return role.toUpperCase();
	}

	function setStatus(text:String, color:Int):Void {
		if (statusText == null)
			return;
		statusText.text = text;
		statusText.color = color;
	}

	function markDirty():Void {
		previewDirty = true;
		dirty = true;
		leaveArmed = false;
		setStatus('Unsaved changes (${DesktopAPI.commandKey}+S to save)', 0xFFFFCC33);
	}

	function pickDiffName():String {
		if (diff != null)
			return diff;

		var list = core.rhythm.DiffsUtils.difficulties;
		var index = funkinIE.menus.FreeplayState.curDiff;
		return (index >= 0 && index < list.length) ? list[index] : 'normal';
	}

	function openChartPicker():Void {
		var dialog = new lime.ui.FileDialog();
		dialog.onSelect.add(function(path:String) {
			path = path.split('\\').join('/');
			if (path.endsWith('/'))
				path = path.substr(0, path.length - 1);
			var folderName = path.split('/').pop();

			prompt.open('Open chart - Difficulty', chartDiff, function(diff:String) {
				diff = StringTools.trim(diff);
				if (diff == '')
					diff = 'normal';

				var config = new SongConfig();
				config.configSongFromAbsPath(path, diff);
				if (config.songData == null) {
					setStatus('Chart "$diff" not found in $folderName.', 0xFFFF5555);
					return;
				}

				var onMod = modding.mods.ModsRegistry.onMod && modding.mods.ModsRegistry.currentMod != '';
				var songDst = onMod ? 'mods/${modding.mods.ModsRegistry.currentMod}/game/songs/$folderName' : 'assets/game/songs/$folderName';

				var existsInEngine = Paths.exists(songDst) || Library.findLib('game/songs/$folderName/charts') != null;

				if (!existsInEngine) {
					var audioSrc = '$path/audio';
					if (Paths.exists(audioSrc)) {
						ChartDefaults.makeDirs('$songDst/audio');
						for (file in sys.FileSystem.readDirectory(audioSrc)) {
							var src = '$audioSrc/$file';
							if (!sys.FileSystem.isDirectory(src))
								sys.io.File.copy(src, '$songDst/audio/$file');
						}
					}
					var chartsSrc = '$path/charts';
					if (Paths.exists(chartsSrc)) {
						ChartDefaults.makeDirs('$songDst/charts');
						for (file in sys.FileSystem.readDirectory(chartsSrc)) {
							var src = '$chartsSrc/$file';
							if (!sys.FileSystem.isDirectory(src))
								sys.io.File.copy(src, '$songDst/charts/$file');
						}
					}
					for (dir in ['meta', 'events']) {
						var dirSrc = '$path/$dir';
						if (!Paths.exists(dirSrc))
							continue;
						ChartDefaults.makeDirs('$songDst/$dir');
						for (file in sys.FileSystem.readDirectory(dirSrc)) {
							var src = '$dirSrc/$file';
							if (!sys.FileSystem.isDirectory(src))
								sys.io.File.copy(src, '$songDst/$dir/$file');
						}
					}
					for (file in ['meta.json', 'events.json']) {
						var src = '$path/$file';
						if (Paths.exists(src))
							sys.io.File.copy(src, '$songDst/$file');
					}
					ChartDefaults.forgetSongPaths(folderName);
					setStatus('Imported "$folderName" into engine.', 0xFF66DD66);
				}

				var finalConfig = new SongConfig();
				finalConfig.configSong(folderName, diff);
				if (finalConfig.songData != null)
					config = finalConfig;

				GameplayEditor.SONG = config;
				GameplayEditor.folder = folderName;
				GameplayEditor.diff = diff;
				Paths.currentSong = folderName;
				MusicBeatState.switchState(() -> new GameplayEditor());
			});
		});
		dialog.browse(lime.ui.FileDialogType.OPEN_DIRECTORY, null, null, 'Select song folder');
	}

	function saveChart():Void {
		if (SONG.songData == null) {
			setStatus('Nothing to save: this song has no chart data.', 0xFFFF5555);
			return;
		}

		final folderPath:String = 'game/songs/$songDir/charts';

		final osuPath = Library.findLib('$folderPath/$chartDiff.osu');
		if (osuPath != null && Paths.exists(osuPath)) {
			setStatus('This chart is an .osu file. Saving to .osu is not supported yet.', 0xFFFF5555);
			return;
		}

		var path = Library.findLib('$folderPath/$chartDiff.json');
		var created:Bool = path == null || !Paths.exists(path);
		if (created)
			path = ChartDefaults.newChartPath(songDir, chartDiff);

		try {
			if (created)
				ChartDefaults.makeDirs(haxe.io.Path.directory(path));

			SONG.songData.notes.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
			SONG.songData.gameplay.events.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
			var events = SONG.songData.gameplay.events;
			var gameplayCopy:Dynamic = Reflect.copy(SONG.songData.gameplay);
			Reflect.deleteField(gameplayCopy, 'ownEvents');
			var chartCopy:Dynamic = Reflect.copy(SONG.songData);
			Reflect.setField(chartCopy, 'gameplay', gameplayCopy);
			var metaFile:Null<String> = switch (metaTarget) {
				case 'diff': 'game/songs/$songDir/meta/$chartDiff.json';
				case 'song': 'game/songs/$songDir/meta.json';
				default: null;
			}
			if (metaFile != null) {
				Reflect.deleteField(chartCopy, 'meta');
				ChartDefaults.saveFile(metaFile, haxe.Json.stringify(SONG.songData.meta, null, '\t'));
			}

			var eventsFile:Null<String> = switch (eventsTarget) {
				case 'diff': 'game/songs/$songDir/events/$chartDiff.json';
				case 'song': 'game/songs/$songDir/events.json';
				default: null;
			}
			if (eventsFile != null) {
				Reflect.setField(gameplayCopy, 'events', []);
				ChartDefaults.saveFile(eventsFile, haxe.Json.stringify({events: events}, null, '\t'));
			} else
				Reflect.setField(gameplayCopy, 'ownEvents', true);

			var lbase:Float = SONG.lbase > 0 ? SONG.lbase : 27500.0 / 1001.0;
			var v2Notes = NoteDataUtil.toV2(SONG.songData.notes, lbase);
			Reflect.setField(chartCopy, 'notes', v2Notes);
			Reflect.setField(chartCopy, 'lbase', lbase);
			sys.io.File.saveContent(path, haxe.Json.stringify(chartCopy));

			var shadowed:Array<String> = [];
			for (kind => target in ['meta' => metaTarget, 'events' => eventsTarget]) {
				if (target == 'song' && Paths.exists(ChartDefaults.writablePath('game/songs/$songDir/$kind/$chartDiff.json')))
					shadowed.push('$kind/$chartDiff.json');
			}
			ChartDefaults.forgetSongPaths(songDir);

			dirty = false;
			leaveArmed = false;

			if (created) {
				isNewChart = false;
				core.rhythm.DiffsUtils.getDifficulty(songDir);
				var index = core.rhythm.DiffsUtils.getDiffIndex(chartDiff);
				if (index >= 0)
					funkinIE.menus.FreeplayState.curDiff = index;
				setStatus('Chart created: $path', 0xFF66DD66);
			} else
				setStatus('Saved: $path (meta ${targetName('meta', metaTarget)}, events ${targetName('events', eventsTarget)})', 0xFF66DD66);

			if (shadowed.length > 0)
				setStatus('Saved, but ${shadowed.join(' and ')} still overrides the shared file. Delete it to use the shared one.', 0xFFFFCC33);
		} catch (e:Dynamic) {
			setStatus('Could not save: $e', 0xFFFF5555);
		}
	}

	override public function destroy():Void {
		prompt.close(false);
		if (director != null)
			director.destroy();
		director = null;
		SaveData.data.logInScreen = previousLogInScreen;
		Console.updateVisibility();
		if (core.ui.FPSCounter.instance != null)
			core.ui.FPSCounter.instance.updateVisibility();

		core.system.Memory.clearGlobalCache();

		super.destroy();
	}

	function endSong() {
		isPlaying = false;
	}

	override public function update(elapsed:Float) {
		if (!ready) {
			super.update(elapsed);
			if (!acceptOption && Controls.BACK)
				leaveEditor();
			return;
		}

		var keysLocked:Bool = prompt.active || prompt.justClosed;
		prompt.justClosed = false;

		if (isPlaying) {
			if (hasAudio)
				RhythmCore.songPosition = songAudio.inst.time;
			else
				RhythmCore.songPosition += elapsed * 1000 * SPEEDS[speedIndex];
		}

		if (RhythmCore.songPosition < lastPosition - 1) {
			tracker.reset();
			seekNotes();
		}
		lastPosition = RhythmCore.songPosition;

		super.update(elapsed);

		if (acceptOption)
			return;

		syncBpmMap();
		infoHUD.updateInfoText(RhythmCore.songPosition, Math.floor(timeRow(RhythmCore.songPosition) + 0.0001), bpmMap.bpmAt(RhythmCore.songPosition));

		try {
			updateMenu(keysLocked);
		} catch (e:Dynamic) {
			Console.log('GameplayEditor: menu error: $e', true);
			setStatus('Menu error: $e', 0xFFFF5555);
		}

		if (director != null) {
			if (!isPlaying && Math.abs(RhythmCore.songPosition - previewLastPos) > 0.5)
				previewDirty = true;

			previewLastPos = RhythmCore.songPosition;

			if (previewDirty && !isPlaying) {
				previewDirty = false;
				resyncPreview();
			}

			if (isPlaying)
				director.advance(RhythmCore.songPosition);
			director.update(isPlaying ? elapsed : 0);

			if (previewLabel != null) {
				previewLabel.text = director.describe();
			}
		}

		if (prompt.active && panelMode == '')
			setStatus('${prompt.label}: ${prompt.text}_    (Enter: accept · Esc: cancel)', 0xFFFFFFFF);

		if (!keysLocked && panelMode == '')
			updateTools();

		if (!keysLocked && FlxG.keys.justPressed.SPACE)
			togglePlay();

		if (audioDirty)
			reloadAudio();

		var totalMs:Float = songLength;

		if (FlxG.mouse.wheel != 0 && !isPlaying && !(panel != null && panel.contains(FlxG.mouse.gameX, FlxG.mouse.gameY))) {
			var ms:Float = FlxG.keys.pressed.SHIFT ? SCROLL_MS * 4 : SCROLL_MS;
			var delta:Float = -FlxG.mouse.wheel * ms;

			RhythmCore.songPosition = Math.max(0, Math.min(RhythmCore.songPosition + delta, totalMs));

			if (hasAudio)
				songAudio.setTime(RhythmCore.songPosition);
			tracker.reset();
		}

		if (isPlaying && totalMs > 0 && RhythmCore.songPosition >= totalMs) {
			RhythmCore.songPosition = totalMs;
			isPlaying = false;
		}

		var panelWasOpen:Bool = panelMode != '';

		if (panelMode != '') {
			hoverBox.visible = false;
			updatePanel(keysLocked);
		} else if (isPlaying) {
			updateSinging();
			hoverBox.visible = false;
		} else if (keysLocked) {
			hoverBox.visible = false;
		} else if (FlxG.keys.justPressed.TAB && dragEntry == null && moveOrigins == null && !boxActive) {
			openPanel('setup');
		} else if (mouseUsed || (overMenu && dragEntry == null && moveOrigins == null && !boxActive)) {
			hoverBox.visible = false;
		} else {
			try {
				updateEditing();
			} catch (e:Dynamic) {
				Console.log('GameplayEditor: editing error: $e', true);
				setStatus('Editing error: $e', 0xFFFF5555);
			}
		}

		camEditor.scroll.y = timeRow(RhythmCore.songPosition) * GRID_SIZE - FlxG.height * 0.5;

		if (!keysLocked && (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS) && FlxG.keys.justPressed.S)
			saveChart();

		if (!keysLocked && Controls.BACK && !panelWasOpen && !menuEscape)
			requestLeave();
	}

	function requestLeave():Void {
		if (dirty && !leaveArmed) {
			leaveArmed = true;
			setStatus('Unsaved changes! Press back again to leave without saving, or ${DesktopAPI.commandKey}+S to save.', 0xFFFF5555);
			return;
		}

		leaveEditor();
	}

	function togglePlay():Void {
		isPlaying = !isPlaying;
		if (isPlaying) {
			seekNotes();
			tracker.reset();
			if (hasAudio) {
				songAudio.setTime(RhythmCore.songPosition);
				songAudio.playAll();
				applySpeed();
				songAudio.resyncVocals();
			}
		} else if (hasAudio) {
			RhythmCore.pause(songAudio);
			songAudio.pauseAll();
		}
	}

	static final DEBUG_INPUT:Bool = false;

	function updateMenu(keysLocked:Bool):Void {
		mouseUsed = false;
		overMenu = false;
		menuEscape = false;
		if (menuBar == null)
			return;

		var meta:Dynamic = SONG.songData.meta;
		var displayName:String = meta.displayName ?? meta.song;
		var title:String = '$displayName / $chartDiff' + (dirty ? '  *' : '');
		if (DEBUG_INPUT) {
			var wp = FlxG.mouse.getWorldPosition(camEditor, mousePoint);
			var col:Int = Math.floor((wp.x - GRID_X) / GRID_SIZE);
			var step:Int = Math.floor(wp.y / GRID_SIZE);
			title = 'mouse ${FlxG.mouse.gameX},${FlxG.mouse.gameY}  col $col  step $step  menu:$overMenu  panel:"$panelMode"  locked:$keysLocked  play:$isPlaying  prompt:${prompt.active}';
		}
		menuBar.setRightText(title);

		var mx:Float = FlxG.mouse.gameX;
		var my:Float = FlxG.mouse.gameY;
		overMenu = menuBar.contains(mx, my);
		if (keysLocked)
			return;

		menuBar.hover(mx, my);
		if (menuBar.isOpen && Controls.BACK) {
			menuBar.close();
			menuEscape = true;
			return;
		}
		if (FlxG.mouse.justPressed)
			mouseUsed = menuBar.click(mx, my);

		if (!mouseUsed && FlxG.mouse.justPressed && panelMode == '' && !isPlaying)
			mouseUsed = clickHeader(mx, my);
		if (!mouseUsed && FlxG.mouse.justPressedRight && panelMode == '' && !isPlaying)
			mouseUsed = clickHeader(mx, my, true);
	}

	function clickHeader(mx:Float, my:Float, pickSkin:Bool = false):Bool {
		if (my < MenuBar.HEIGHT || my >= MenuBar.HEIGHT + HEADER_H)
			return false;

		for (i in 0...columnLabels.length) {
			var label = columnLabels[i];
			var x:Float = GRID_X + label.column * GRID_SIZE;
			if (mx < x || mx >= x + label.lanes * GRID_SIZE)
				continue;

			var index:Int = -1;
			for (k in 0...SONG.chars.length) {
				if (SONG.chars[k].id == label.id)
					index = k;
			}
			if (index < 0)
				return true;

			var charIndex:Int = index;
			if (pickSkin) {
				var c = SONG.chars[charIndex];
				openPicker('Note skin for ${roleName(label.role)}', NoteSkinLoader.list(), c.strums?.noteSkin ?? SONG.noteSkin,
					function(skin:String) {
						if (c.strums == null)
							c.strums = {};
						c.strums.noteSkin = skin;
						restartEditor();
					});
				return true;
			}
			openPicker('Character for ${roleName(label.role)}', ChartDefaults.listNames('characters'), SONG.chars[charIndex].name ?? '',
				function(name:String) {
					setCharacterFile(charIndex, name);
				});
			return true;
		}
		return false;
	}

	function toggleView(i:Int):Void {
		viewState[i] = !viewState[i];
		applyView();
	}

	function toggleFollow():Void {
		if (director == null)
			return;
		director.follow = !director.follow;
		if (director.follow)
			director.snapNow();
		refreshTools();
	}

	function toggleMetronome():Void {
		metronome = !metronome;
		refreshTools();
	}

	function toggleHitsounds():Void {
		hitsounds = !hitsounds;
		refreshTools();
	}

	function cutSelection():Void {
		copySelection();
		deleteSelected();
	}

	function buildMenus():Array<MenuDef> {
		function item(label:String, ?shortcut:String, ?action:Void->Void, ?checked:Void->Bool):MenuItem {
			return {
				label: label,
				shortcut: shortcut,
				action: action,
				checked: checked
			};
		}
		var line:MenuItem = {label: '', separator: true};

		return [
			{
				title: 'File',
				items: () -> [
					item('New chart...', '${DesktopAPI.commandKey}+N', openNew),
					item('Import chart/song...', '${DesktopAPI.commandKey}+O', openChartPicker),
					line,
					item('Save', '${DesktopAPI.commandKey}+S', saveChart),
					line,
					item('Leave editor', 'Esc', requestLeave)
				]
			},
			{
				title: 'Edit',
				items: () -> [
					item('Undo', '${DesktopAPI.commandKey}+Z', undo),
					item('Redo', '${DesktopAPI.commandKey}+Y', redo),
					line,
					item('Copy', '${DesktopAPI.commandKey}+C', copySelection),
					item('Cut', '${DesktopAPI.commandKey}+X', cutSelection),
					item('Paste', '${DesktopAPI.commandKey}+V', pasteClipboard),
					line,
					item('Select all', '${DesktopAPI.commandKey}+A', selectAll),
					item('Delete selected', 'Del', deleteSelected)
				]
			},
			{
				title: 'View',
				items: () -> [
					item('Help bar', '1', () -> toggleView(0), () -> viewState[0]),
					item('Time info', '2', () -> toggleView(1), () -> viewState[1]),
					item('Tools info', '3', () -> toggleView(2), () -> viewState[2]),
					item('Preview info', '4', () -> toggleView(3), () -> viewState[3]),
					line,
					item('Camera follow in preview', 'F', toggleFollow, () -> director != null && director.follow)
				]
			},
			{
				title: 'Audio',
				items: () -> [
					item(isPlaying ? 'Pause' : 'Play', 'Space', togglePlay),
					line,
					item('Audio Config: inst, voices', '', () -> openPanel('audio')),
					line,
					item('Metronome', 'M', toggleMetronome, () -> metronome),
					item('Hit sounds', 'H', toggleHitsounds, () -> hitsounds),
					line,
					item('Playback speed: x' + SPEEDS[speedIndex]),
					item('Slower', ',', () -> changeSpeed(-1)),
					item('Faster', '.', () -> changeSpeed(1))
				]
			},
			{
				title: 'Chart',
				items: () -> [
					item('Setup: stage, characters, speed, BPM', 'Tab', () -> openPanel('setup')),
					item('Add character...', null, openCharacterPicker),
					item('Need Voices...', null, openCharacterPicker),
					line,
					item('Snap: 1/' + SNAPS[snapIndex]),
					item('Finer snap', 'E', () -> changeSnap(1)),
					item('Coarser snap', 'Q', () -> changeSnap(-1)),
					line,
					item('Note type: ' + noteType),
					item('Next note type', 'T', () -> cycleType(1)),
					item('New note type...', 'Shift+T', askNewType)
				]
			},
			{
				title: 'Help',
				items: () -> [
					item('Click on the grid: add a note'),
					item('Drag down from a note: sustain'),
					item('Drag a note: move it'),
					item('Right click: remove a note or event'),
					item('Shift+click or drag: select notes'),
					item('Wheel: scroll the song'),
					item('EVT column: click to add or edit an event')
				]
			}
		];
	}

	function leaveEditor():Void {
		acceptOption = true;
		songAudio.stopAll();

		if (chartOnDisk()) {
			var index = core.rhythm.DiffsUtils.getDiffIndex(chartDiff);
			if (index < 0)
				index = funkinIE.menus.FreeplayState.curDiff;

			MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(songDir, index));
		} else if (DebugMenu.inDebugMenu)
			MusicBeatState.switchState(() -> new DebugMenu());
		else
			MusicBeatState.switchState(() -> new funkinIE.menus.FreeplayState());
	}

	function updateTools():Void {
		if (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS)
			return;

		if (FlxG.keys.justPressed.Q)
			changeSnap(-1);
		if (FlxG.keys.justPressed.E)
			changeSnap(1);

		if (FlxG.keys.justPressed.M)
			toggleMetronome();
		if (FlxG.keys.justPressed.H)
			toggleHitsounds();

		var viewKeys = [
			FlxG.keys.justPressed.ONE,
			FlxG.keys.justPressed.TWO,
			FlxG.keys.justPressed.THREE,
			FlxG.keys.justPressed.FOUR
		];
		for (i in 0...viewKeys.length) {
			if (viewKeys[i])
				toggleView(i);
		}
		if (FlxG.keys.justPressed.F1)
			toggleView(0);

		if (FlxG.keys.justPressed.F)
			toggleFollow();

		if (FlxG.keys.justPressed.COMMA)
			changeSpeed(-1);
		if (FlxG.keys.justPressed.PERIOD)
			changeSpeed(1);
	}

	function changeSnap(dir:Int):Void {
		snapIndex = Std.int(Math.max(0, Math.min(snapIndex + dir, SNAPS.length - 1)));
		refreshTools();
	}

	function changeSpeed(dir:Int):Void {
		speedIndex = Std.int(Math.max(0, Math.min(speedIndex + dir, SPEEDS.length - 1)));
		applySpeed();
		refreshTools();
	}

	function applySpeed():Void {
		var rate:Float = SPEEDS[speedIndex];
		songAudio.forEachAlive(function(s:flixel.sound.FlxSound) {
			if (s != null)
				s.pitch = rate;
		});
	}

	function applyView():Void {
		var showHelp:Bool = viewState[0];
		if (helpBar != null)
			helpBar.visible = showHelp;
		if (helpText != null)
			helpText.visible = showHelp;
		if (helpTopLine != null)
			helpTopLine.visible = showHelp;
		if (infoHUD != null)
			infoHUD.visible = viewState[1];
		if (toolText != null)
			toolText.visible = viewState[2];
		if (toolCard != null)
			toolCard.visible = viewState[2];
		if (previewLabel != null)
			previewLabel.visible = viewState[3];
	}

	function refreshTools():Void {
		if (toolText == null)
			return;

		var follow:Bool = director != null && director.follow;
		var cap = new flixel.text.FlxText.FlxTextFormatMarkerPair(new flixel.text.FlxText.FlxTextFormat(EditorWidgets.MUTED), '<c>');
		var on = new flixel.text.FlxText.FlxTextFormatMarkerPair(new flixel.text.FlxText.FlxTextFormat(EditorWidgets.GOOD), '<g>');
		var off = new flixel.text.FlxText.FlxTextFormatMarkerPair(new flixel.text.FlxText.FlxTextFormat(EditorWidgets.MUTED), '<d>');
		toolText.applyMarkup('<c>SNAP<c> 1/${SNAPS[snapIndex]}    <c>TYPE<c> $noteType    <c>SPEED<c> x${SPEEDS[speedIndex]}\n'
			+
			'<c>METRONOME<c> ${metronome ? "<g>on<g>" : "<d>off<d>"}    <c>HIT SOUNDS<c> ${hitsounds ? "<g>on<g>" : "<d>off<d>"}    <c>CAMERA FOLLOW<c> ${follow ? "<g>on<g>" : "<d>off<d>"}',
			[cap, on, off]);
	}

	function cycleName(list:Array<String>, current:String, dir:Int):String {
		if (list.length == 0)
			return current;

		var i:Int = list.indexOf(current);
		if (i < 0)
			return list[dir > 0 ? 0 : list.length - 1];
		return list[((i + dir) % list.length + list.length) % list.length];
	}

	function typeList():Array<String> {
		var list:Array<String> = ['normal'];
		for (n in SONG.songData.notes) {
			if (n.type != null && !list.contains(n.type))
				list.push(n.type);
		}
		for (t in customTypes) {
			if (!list.contains(t))
				list.push(t);
		}
		if (!list.contains(noteType))
			list.push(noteType);
		return list;
	}

	function cycleType(dir:Int):Void {
		noteType = cycleName(typeList(), noteType, dir);
		applyTypeToSelection();
		refreshTools();
	}

	function applyTypeToSelection():Void {
		if (selected.length == 0)
			return;

		pushUndo();
		for (e in selected) {
			e.data.type = noteType;
			refreshTypeMark(e);
		}
		markDirty();
	}

	function askNewType():Void {
		prompt.open('New note type', '', function(name:String) {
			name = StringTools.trim(name);
			if (name == '')
				return;
			customTypes.push(name);
			noteType = name;
			applyTypeToSelection();
			refreshTools();
		});
	}

	function refreshTypeMark(entry:NoteEntry):Void {
		var typed:Bool = entry.data.type != null && entry.data.type != 'normal';

		if (typed && entry.typeMark == null) {
			entry.typeMark = new FlxSprite().makeGraphic(10, 10, 0xFFFF66FF);
			entry.typeMark.active = false;
			noteGroup.add(entry.typeMark);
		} else if (!typed && entry.typeMark != null) {
			noteGroup.remove(entry.typeMark, true);
			entry.typeMark.destroy();
			entry.typeMark = null;
		}

		if (entry.typeMark != null)
			entry.typeMark.setPosition(cellX(entry.data) + GRID_SIZE - 12, cellY(entry.data) + 2);
	}

	function copySelection():Void {
		if (selected.length == 0)
			return;

		var firstTime:Float = 1e12;
		for (e in selected)
			firstTime = Math.min(firstTime, e.data.time);

		clipboard = [
			for (e in selected)
				{
					col: charColumnOffset.get(e.data.char) + e.data.lane,
					dt: e.data.time - firstTime,
					data: Reflect.copy(e.data)
				}
		];
		setStatus('Copied ${clipboard.length} notes', 0xFFDDDDDD);
	}

	function pasteClipboard():Void {
		if (clipboard.length == 0) {
			setStatus('Nothing to paste: select notes and press ${DesktopAPI.commandKey}+C first.', 0xFFDDDDDD);
			return;
		}

		var baseRow:Float = Math.floor(timeRow(RhythmCore.songPosition) / snapRows() + 0.0001) * snapRows();
		var baseTime:Float = rowTime(baseRow);

		pushUndo();
		clearSelection();

		var added:Int = 0;
		for (c in clipboard) {
			if (c.col >= columnOwners.length)
				continue;

			var owner = columnOwners[c.col];
			var note:core.schema.data.song.SongData.NoteData = {
				char: owner.char,
				lane: owner.lane,
				time: baseTime + c.dt,
				type: c.data.type,
				length: c.data.length
			};

			if (timeRow(note.time + note.length) > totalSteps - 1)
				continue;

			SONG.songData.notes.push(note);
			var entry = addNoteSprites(note);
			if (entry != null) {
				selectEntry(entry);
				added++;
			}
		}

		prepareSinging();
		markDirty();
		setStatus('Pasted $added notes', 0xFFDDDDDD);
	}

	function charIds():Array<String> {
		return [for (c in SONG.chars) c.id];
	}

	function buildEvents():Void {
		eventGroup = new flixel.group.FlxGroup();
		eventGroup.active = false;
		add(eventGroup);

		for (ev in SONG.songData.gameplay.events)
			addEventSprite(ev);
	}

	function addEventSprite(data:core.schema.data.song.SongData.EventsData):EventEntry {
		var box = new FlxSprite().makeGraphic(GRID_SIZE - 4, GRID_SIZE - 4, FlxColor.WHITE);
		box.active = false;
		eventGroup.add(box);

		var label = new flixel.text.FlxText(0, 0, GRID_SIZE, '', 11);
		label.setFormat(null, 11, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		label.active = false;
		eventGroup.add(label);

		var entry:EventEntry = {data: data, box: box, label: label};
		eventEntries.push(entry);
		refreshEvent(entry);
		return entry;
	}

	function destroyEventSprites(entry:EventEntry):Void {
		for (spr in [entry.box, entry.label]) {
			eventGroup.remove(spr, true);
			spr.destroy();
		}
	}

	function refreshEvent(entry:EventEntry):Void {
		var x:Float = GRID_X + columnOwners.length * GRID_SIZE;
		var y:Float = timeRow(entry.data.time) * GRID_SIZE;

		entry.box.setPosition(x + 2, y + 2);
		entry.box.color = EditorWidgets.eventColor(entry.data.name);

		entry.label.text = EditorWidgets.eventAbbreviation(entry.data.name);
		entry.label.setPosition(x, y + 9);
		entry.label.color = entry == panelEvent ? FlxColor.YELLOW : FlxColor.WHITE;
	}

	function refreshEventMarks():Void {
		for (e in eventEntries)
			refreshEvent(e);
	}

	function findEvent(worldY:Float):EventEntry {
		var best:EventEntry = null;
		var bestDistance:Float = 1e9;
		for (e in eventEntries) {
			var top:Float = timeRow(e.data.time) * GRID_SIZE;
			if (worldY >= top && worldY < top + GRID_SIZE) {
				var distance:Float = Math.abs(worldY - (top + GRID_SIZE * 0.5));
				if (distance < bestDistance) {
					best = e;
					bestDistance = distance;
				}
			}
		}
		return best;
	}

	function createEvent(row:Float):EventEntry {
		var template = funkinIE.game.controllers.events.EventManager.findSchema(lastEventName) ?? funkinIE.game.controllers.events.EventManager.schemas[0];
		var data:core.schema.data.song.SongData.EventsData = {
			name: template.name,
			time: rowTime(row),
			arguments: funkinIE.game.controllers.events.EventManager.defaultArgs(template, charIds(), SONG.songData.meta.bpm)
		};

		SONG.songData.gameplay.events.push(data);
		return addEventSprite(data);
	}

	function removeEvent(entry:EventEntry):Void {
		if (panelEvent == entry)
			closePanel();

		SONG.songData.gameplay.events.remove(entry.data);
		eventEntries.remove(entry);
		destroyEventSprites(entry);
	}

	function ensureArgs(data:core.schema.data.song.SongData.EventsData):Void {
		if (data.arguments == null || Std.isOfType(data.arguments, Array))
			data.arguments = {};
	}

	function argValue(data:core.schema.data.song.SongData.EventsData, key:String):Dynamic {
		if (data.arguments == null || Std.isOfType(data.arguments, Array))
			return null;
		return Reflect.field(data.arguments, key);
	}

	function applyBpm(bpm:Float):Void {
		if (Math.isNaN(bpm))
			return;

		bpm = Math.round(Math.max(20, Math.min(bpm, 400)) * 100) / 100;
		if (bpm == SONG.songData.meta.bpm)
			return;

		SONG.songData.meta.bpm = bpm;
		SONG.bpmSong = bpm;
		RhythmCore.changeBPM(bpm);
		tracker.reset();

		songLength = songLengthMs();
		syncBpmMap(true);

		markDirty();
	}

	function setSpeedValue(speed:Float):Void {
		speed = Math.round(Math.max(0.5, Math.min(speed, 6)) * 100) / 100;
		SONG.songData.meta.speed = speed;
		SONG.speed = speed;
		markDirty();
	}

	static final PICK_VISIBLE:Int = 10;

	var pickItems:Array<String> = [];
	var pickIndex:Int = -1;
	var pickOffset:Int = 0;
	var pickTitle:String = '';
	var pickReturn:String = '';
	var pickCurrent:String = '';
	var pickChoose:String->Void = null;

	function openPanel(mode:String):Void {
		panelMode = mode;
		panelRow = 0;
		panelUndoPushed = false;
		refreshPanel();
	}

	function closePanel():Void {
		prompt.close(false);
		panelMode = '';
		panelEvent = null;
		pickChoose = null;
		if (panel != null)
			panel.hide();
		refreshEventMarks();
	}

	function openEventPanel(entry:EventEntry):Void {
		panelEvent = entry;
		lastEventName = entry.data.name;
		openPanel('event');
		refreshEventMarks();
	}

	function pushUndoOnce():Void {
		if (panelUndoPushed)
			return;
		panelUndoPushed = true;
		pushUndo();
	}

	function eventFields():Array<EventField> {
		if (panelEvent == null)
			return [];
		var template = EventManager.findSchema(panelEvent.data.name);
		return template != null ? template.fields : [];
	}

	function panelRowCount():Int {
		if (panelMode == 'setup')
			return SONG.chars.length + 6;
		if (panelMode == 'audio')
			return (SONG.vocs.length ?? 0) + 4;
		if (panelMode == 'event')
			return 4 + eventFields().length;
		return 1;
	}

	function openPicker(title:String, items:Array<String>, current:String, choose:String->Void):Void {
		if (items.length == 0) {
			setStatus('Nothing to choose from for "$title".', 0xFFFF5555);
			return;
		}

		if (panelMode != 'pick')
			pickReturn = panelMode;
		pickTitle = title;
		pickItems = items;
		pickCurrent = current;
		pickChoose = choose;
		pickIndex = Std.int(Math.max(0, items.indexOf(current)));
		pickOffset = Std.int(Math.max(0, Math.min(pickIndex - 3, items.length - PICK_VISIBLE)));
		panelMode = 'pick';
		refreshPanel();
	}

	function closePicker(chosen:Bool):Void {
		var choose = pickChoose;
		var value:String = pickIndex >= 0 && pickIndex < pickItems.length ? pickItems[pickIndex] : null;
		pickChoose = null;
		panelMode = pickReturn;

		if (panelMode == '' && panel != null)
			panel.hide();
		else
			refreshPanel();

		if (chosen && choose != null && value != null)
			choose(value);
	}

	function openCharacterPicker():Void {
		openPicker('Add a character: choose its file', ChartDefaults.listNames('characters'), '', function(name:String) {
			addCharacter(name);
		});
	}

	function updatePicker():Void {
		if ((Controls.BACK && !menuEscape) || FlxG.keys.justPressed.TAB) {
			closePicker(false);
			return;
		}

		var count:Int = pickItems.length;
		var moved:Bool = false;
		if (FlxG.keys.justPressed.UP) {
			pickIndex = Std.int(Math.max(-1, pickIndex - 1));
			moved = true;
		}
		if (FlxG.keys.justPressed.DOWN) {
			pickIndex = Std.int(Math.min(count - 1, pickIndex + 1));
			moved = true;
		}
		if (moved && pickIndex >= 0) {
			if (pickIndex < pickOffset)
				pickOffset = pickIndex;
			if (pickIndex >= pickOffset + PICK_VISIBLE)
				pickOffset = pickIndex - PICK_VISIBLE + 1;
		}

		var mx:Float = FlxG.mouse.gameX;
		var my:Float = FlxG.mouse.gameY;
		if (FlxG.mouse.wheel != 0 && panel.contains(mx, my))
			pickOffset -= FlxG.mouse.wheel;
		pickOffset = Std.int(Math.max(0, Math.min(pickOffset, count - PICK_VISIBLE)));

		var hit = panel.hit(mx, my);
		if (hit.row >= 0 && (FlxG.mouse.deltaViewX != 0 || FlxG.mouse.deltaViewY != 0))
			pickIndex = hit.row == 0 ? -1 : pickOffset + hit.row - 1;

		if (FlxG.keys.justPressed.ENTER) {
			closePicker(pickIndex >= 0);
			return;
		}

		if (!mouseUsed && FlxG.mouse.justPressed && hit.row >= 0) {
			pickIndex = hit.row == 0 ? -1 : pickOffset + hit.row - 1;
			closePicker(pickIndex >= 0);
			return;
		}

		refreshPanel();
	}

	function setStage(name:String):Void {
		SONG.songData.meta.stage = name;
		SONG.stage = name;
		reloadPreview();
		markDirty();
	}

	function setCharacterFile(index:Int, name:String):Void {
		if (index < 0 || index >= SONG.chars.length)
			return;
		SONG.chars[index].name = name;
		reloadPreview();
		markDirty();
	}

	function setEventType(name:String):Void {
		if (panelEvent == null)
			return;
		pushUndoOnce();
		panelEvent.data.name = name;
		panelEvent.data.arguments = EventManager.defaultArgs(EventManager.findSchema(name),
			charIds(), SONG.songData.meta.bpm);
		lastEventName = name;
		refreshEvent(panelEvent);
		markDirty();
	}

	function deleteOpenEvent():Void {
		if (panelEvent == null)
			return;
		var entry = panelEvent;
		closePanel();
		pushUndo();
		removeEvent(entry);
		markDirty();
	}

	function askRemoveCharacter(index:Int):Void {
		if (index < 0 || index >= SONG.chars.length)
			return;

		if (removeArmed == index) {
			removeArmed = -1;
			removeCharacter(index);
			return;
		}

		var c = SONG.chars[index];
		var count:Int = 0;
		for (n in SONG.songData.notes) {
			if (n.char == c.id)
				count++;
		}
		removeArmed = index;
		setStatus('Click Sure? (or press Del) again to remove "${c.id}" and its $count notes. This cannot be undone.', 0xFFFFCC33);
	}

	function panelClick(row:Int, part:Int):Void {
		var dir:Int = part == 1 ? -1 : (part == 2 ? 1 : 0);
		panelRow = row;

		switch (panelMode) {
			case 'setup':
				var chars:Int = SONG.chars.length;
				if (row == 0) {
					if (dir != 0)
						changeSetupRow(dir);
					else
						openPicker('Stage', ChartDefaults.listNames('stages'), SONG.songData.meta.stage ?? '', setStage);
				} else if (row <= chars) {
					var index:Int = row - 1;
					if (part == 3)
						cycleRole(index);
					else if (part == 4)
						askRemoveCharacter(index);
					else if (dir != 0)
						changeSetupRow(dir);
					else
						openPicker('Character file for "' + SONG.chars[index].id + '"', ChartDefaults.listNames('characters'), SONG.chars[index].name ?? '',
							function(name:String) {
								setCharacterFile(index, name);
							});
				} else if (row == chars + 1 || row == chars + 2) {
					if (dir != 0)
						changeSetupRow(dir);
					else
						typeRow();
				} else if (row == chars + 3) {
					openCharacterPicker();
				} else if (row == chars + 4) {
					metaTarget = cycleTarget(metaTarget, dir != 0 ? dir : 1);
				} else if (row == chars + 5) {
					eventsTarget = cycleTarget(eventsTarget, dir != 0 ? dir : 1);
				}
			case 'event':
				if (panelEvent != null) {
					var fields = eventFields();
					if (row == 0) {
						if (dir != 0)
							changeEventRow(dir);
					} else if (row == 1) {
						if (dir != 0)
							changeEventRow(dir);
						else
							openPicker('Event type', EventManager.schemaNames(), panelEvent.data.name, setEventType);
					} else if (row < 2 + fields.length) {
						var field = fields[row - 2];
						var shown:Dynamic = argValue(panelEvent.data, field.key);
						var shownText:String = shown == null ? '' : Std.string(shown);

						if (dir != 0)
							changeEventRow(dir);
						else if (field.kind == 'char')
							openPicker(field.key, charIds(), shownText, function(name:String) {
								setEventField(field, name);
							});
						else if (field.kind == 'charName')
							openPicker(field.key, ChartDefaults.listNames('characters'), shownText, function(name:String) {
								setEventField(field, name);
							});
						else if (field.kind == 'bool')
							changeEventRow(1);
						else
							typeRow();
					} else if (row == 2 + fields.length) {
						deleteOpenEvent();
					} else {
						closePanel();
					}
				}
			case 'audio':
				var vocs:Int = SONG.vocs.length ?? 0;
				if (row == 0) {
					setNeedVoices(!SONG.needVoices);
				} else if (row == 1) {
					if (dir != 0)
						changeAudioRow(dir);
					else
						prompt.open('Inst prefix', SONG.instPrefix, function(text:String) {
							setInstPrefix(text);
						});
				} else if (row == 2) {
					if (dir != 0)
						changeAudioRow(dir);
					else
						prompt.open('Voices prefix', SONG.vocPrefix, function(text:String) {
							setVocPrefix(text);
						});
				} else if (row >= 3 && row <= vocs + 2) {
					var index:Int = row - 3;
					if (part == 3) {
						removeVoc(index);
						if (panelRow >= panelRowCount())
							panelRow = panelRowCount() - 1;
					} else if (dir == 0) {
						prompt.open('Voice file ' + (index + 1), SONG.vocs[index], function(text:String) {
							setVoc(index, text);
						});
					}
				} else if (row == vocs + 3) {
					addVoc();
				}
		}
	}

	function updatePanel(locked:Bool):Void {
		if (locked) {
			refreshPanel();
			return;
		}

		if (panelMode == 'pick') {
			updatePicker();
			return;
		}

		if ((Controls.BACK && !menuEscape) || FlxG.keys.justPressed.TAB) {
			closePanel();
			return;
		}

		var rows:Int = panelRowCount();
		if (removeArmed >= 0 && panelRow != removeArmed + 1)
			removeArmed = -1;

		var hit = panel.hit(FlxG.mouse.gameX, FlxG.mouse.gameY);
		if (hit.row >= 0 && hit.row < rows && (FlxG.mouse.deltaViewX != 0 || FlxG.mouse.deltaViewY != 0))
			panelRow = hit.row;

		if (!mouseUsed && FlxG.mouse.justPressed && hit.row >= 0 && hit.row < rows) {
			panelClick(hit.row, hit.part);
			refreshPanel();
			return;
		}

		if (panelMode == 'setup' && panelRow >= 1 && panelRow <= SONG.chars.length) {
			var index:Int = panelRow - 1;
			if (FlxG.keys.justPressed.R) {
				cycleRole(index);
				return;
			}
			if (FlxG.keys.justPressed.DELETE)
				askRemoveCharacter(index);
		}

		if (FlxG.keys.justPressed.UP)
			panelRow = (panelRow + rows - 1) % rows;
		if (FlxG.keys.justPressed.DOWN)
			panelRow = (panelRow + 1) % rows;

		if (panelMode == 'event' && panelEvent != null && FlxG.keys.justPressed.DELETE) {
			deleteOpenEvent();
			return;
		}

		var dir:Int = FlxG.keys.justPressed.LEFT ? -1 : (FlxG.keys.justPressed.RIGHT ? 1 : 0);
		if (dir != 0) {
			if (panelMode == 'setup')
				changeSetupRow(dir);
			else if (panelMode == 'audio')
				changeAudioRow(dir);
			else
				changeEventRow(dir);
		}

		if (FlxG.keys.justPressed.ENTER)
			panelClick(panelRow, 0);

		refreshPanel();
	}

	function changeSetupRow(dir:Int):Void {
		var big:Bool = FlxG.keys.pressed.SHIFT;
		var chars:Int = SONG.chars.length;

		if (panelRow == 0) {
			var stages = ChartDefaults.listNames('stages');
			if (stages.length == 0)
				return;
			setStage(cycleName(stages, SONG.songData.meta.stage, dir));
		} else if (panelRow <= chars) {
			var names = ChartDefaults.listNames('characters');
			if (names.length == 0)
				return;
			var index:Int = panelRow - 1;
			setCharacterFile(index, cycleName(names, SONG.chars[index].name, dir));
		} else if (panelRow == chars + 1)
			setSpeedValue(SONG.songData.meta.speed + dir * (big ? 1 : 0.1));
		else if (panelRow == chars + 2)
			applyBpm(SONG.songData.meta.bpm + dir * (big ? 10 : 1));
		else if (panelRow == chars + 4)
			metaTarget = cycleTarget(metaTarget, dir);
		else if (panelRow == chars + 5)
			eventsTarget = cycleTarget(eventsTarget, dir);
	}

	function changeAudioRow(dir:Int):Void {
		var vocs:Int = SONG.vocs.length ?? 0;
		if (panelRow == 0)
			setNeedVoices(!SONG.needVoices);
	}

	function setNeedVoices(value:Bool):Void {
		SONG.needVoices = value;
		SONG.songData.meta.needVoices = value;
		audioDirty = true;
		markDirty();
	}

	function setInstPrefix(value:String):Void {
		SONG.instPrefix = value;
		SONG.songData.meta.instPrefix = value;
		audioDirty = true;
		markDirty();
	}

	function setVocPrefix(value:String):Void {
		SONG.vocPrefix = value;
		SONG.songData.meta.vocPrefix = value;
		audioDirty = true;
		markDirty();
	}

	function setVoc(index:Int, value:String):Void {
		if (SONG.vocs == null || index < 0 || index >= SONG.vocs.length)
			return;
		SONG.vocs[index] = value;
		SONG.songData.meta.vocs = SONG.vocs;
		audioDirty = true;
		markDirty();
	}

	function addVoc():Void {
		if (SONG.vocs == null)
			SONG.vocs = [];
		SONG.vocs.push('');
		SONG.songData.meta.vocs = SONG.vocs;
		markDirty();
		var index:Int = SONG.vocs.length - 1;
		panelRow = index + 3;
		prompt.open('Voice file ' + (index + 1), '', function(text:String) {
			setVoc(index, text);
		});
	}

	function removeVoc(index:Int):Void {
		if (SONG.vocs == null || index < 0 || index >= SONG.vocs.length)
			return;
		SONG.vocs.splice(index, 1);
		SONG.songData.meta.vocs = SONG.vocs;
		audioDirty = true;
		markDirty();
	}

	function changeEventRow(dir:Int):Void {
		if (panelEvent == null)
			return;

		var big:Bool = FlxG.keys.pressed.SHIFT;
		var data = panelEvent.data;
		var fields = eventFields();

		if (panelRow == 0) {
			pushUndoOnce();
			var row:Float = timeRow(data.time) + dir * snapRows() * (big ? 4 : 1);
			data.time = rowTime(Math.max(0, Math.min(row, totalSteps - 1)));
		} else if (panelRow == 1) {
			setEventType(cycleName(EventManager.schemaNames(), data.name, dir));
			return;
		} else if (panelRow < 2 + fields.length) {
			var field = fields[panelRow - 2];
			pushUndoOnce();
			ensureArgs(data);

			var current:Dynamic = argValue(data, field.key);
			switch (field.kind) {
				case 'char':
					Reflect.setField(data.arguments, field.key, cycleName(charIds(), Std.string(current), dir));
				case 'charName':
					Reflect.setField(data.arguments, field.key, cycleName(ChartDefaults.listNames('characters'), Std.string(current), dir));
				case 'bool':
					Reflect.setField(data.arguments, field.key, current != true);
				case 'float':
					var value:Float = Std.parseFloat(Std.string(current));
					if (Math.isNaN(value))
						value = 0;
					value += dir * (field.step ?? 1) * (big ? 10 : 1);
					if (field.min != null)
						value = Math.max(field.min, value);
					if (field.max != null)
						value = Math.min(field.max, value);
					Reflect.setField(data.arguments, field.key, Math.round(value * 1000) / 1000);
				default:
			}
		} else
			return;

		refreshEvent(panelEvent);
		markDirty();
	}

	function typeRow():Void {
		if (panelMode == 'setup') {
			var chars:Int = SONG.chars.length;
			if (panelRow == chars + 1) {
				prompt.open('Scroll speed', Std.string(SONG.songData.meta.speed), function(text:String) {
					var value:Float = Std.parseFloat(text);
					if (!Math.isNaN(value))
						setSpeedValue(value);
				});
			} else if (panelRow == chars + 2) {
				prompt.open('BPM', Std.string(SONG.songData.meta.bpm), function(text:String) {
					var value:Float = Std.parseFloat(text);
					if (!Math.isNaN(value))
						applyBpm(value);
				});
			}
		} else if (panelMode == 'event' && panelEvent != null && panelRow >= 2 && panelRow < 2 + eventFields().length) {
			var field = eventFields()[panelRow - 2];
			var shown:Dynamic = argValue(panelEvent.data, field.key);
			prompt.open(field.key, shown == null ? '' : Std.string(shown), function(text:String) {
				setEventField(field, text);
			});
		} else if (panelMode == 'audio') {
			if (panelRow == 1)
				prompt.open('Inst prefix', SONG.instPrefix, function(text:String) {
					setInstPrefix(text);
				});
			else if (panelRow == 2)
				prompt.open('Voices prefix', SONG.vocPrefix, function(text:String) {
					setVocPrefix(text);
				});
			else if (panelRow >= 3 && panelRow <= (SONG.vocs.length ?? 0) + 2)
			{
				var index:Int = panelRow - 3;
				prompt.open('Voice file ' + (index + 1), SONG.vocs[index], function(text:String) {
					setVoc(index, text);
				});
			}
		}
	}

	function setEventField(field:EventField, text:String):Void {
		if (panelEvent == null)
			return;

		var value:Dynamic = text;
		if (field.kind == 'float') {
			var number:Float = Std.parseFloat(text);
			if (Math.isNaN(number))
				return;
			if (field.min != null)
				number = Math.max(field.min, number);
			if (field.max != null)
				number = Math.min(field.max, number);
			value = number;
		}

		pushUndoOnce();
		ensureArgs(panelEvent.data);
		Reflect.setField(panelEvent.data.arguments, field.key, value);
		refreshEvent(panelEvent);
		markDirty();
	}

	function formatSeconds(ms:Float):String {
		return Std.string(Math.round(ms) / 1000) + 's';
	}

	function refreshPanel():Void {
		if (panel == null)
			return;
		if (panelMode == '') {
			panel.hide();
			return;
		}

		var rows:Array<PanelRow> = [];
		var footer:String = '';
		var selected:Int = panelRow;

		if (panelMode == 'setup') {
			rows.push({label: 'Stage', value: SONG.songData.meta.stage ?? ChartDefaults.FALLBACK_STAGE, arrows: true});
			for (i in 0...SONG.chars.length) {
				var c = SONG.chars[i];
				rows.push({
					label: roleName(c.role) + ' (' + c.id + ')',
					value: c.name ?? c.id,
					arrows: true,
					buttons: ['Role', removeArmed == i ? 'Sure?' : 'Remove']
				});
			}
			rows.push({label: 'Scroll speed', value: Std.string(SONG.songData.meta.speed), arrows: true});
			rows.push({label: 'BPM', value: Std.string(SONG.songData.meta.bpm), arrows: true});
			rows.push({label: '+ Add character', value: '', wide: true});
			rows.push({label: 'Save meta', value: targetName('meta', metaTarget), arrows: true});
			rows.push({label: 'Save events', value: targetName('events', eventsTarget), arrows: true});

			footer = 'The grid follows the "Change BPM" events, each step keeps its length in time.';
			if (prompt.active)
				footer = prompt.label + ': ' + prompt.text + '_    (Enter: accept, Esc: cancel)';

			panel.show('SETUP', 'Click a name to choose it from a list. Use < > to change a value (Shift: bigger steps). Click a number to type it.', rows,
				selected, footer);
		} else if (panelMode == 'event' && panelEvent != null) {
			var data = panelEvent.data;
			var fields = eventFields();

			rows.push({label: 'Time', value: formatSeconds(data.time), arrows: true});
			rows.push({label: 'Type', value: data.name, arrows: true});
			for (f in fields) {
				var shown:Dynamic = argValue(data, f.key);
				var shownText:String = shown == null ? '' : Std.string(shown);
				if (f.kind == 'bool')
					shownText = shown == true ? 'on' : 'off';
				rows.push({label: f.key, value: shownText, arrows: f.kind != 'text'});
			}
			rows.push({label: 'Delete this event', value: '', wide: true});
			rows.push({
				label: 'Close',
				value: '',
				wide: true,
				dim: true
			});

			if (EventManager.findSchema(data.name) == null)
				footer = 'A custom event: edit its arguments in the chart file. ' + haxe.Json.stringify(data.arguments);
			if (prompt.active)
				footer = prompt.label + ': ' + prompt.text + '_    (Enter: accept, Esc: cancel)';

			panel.show('EVENT', 'Click a value to choose it from a list or type it. Use < > to change it.', rows, selected, footer);
		} else if (panelMode == 'audio') {
			rows.push({label: 'Need voices', value: SONG.needVoices ? 'on' : 'off', arrows: true});
			rows.push({label: 'Inst prefix', value: SONG.instPrefix == '' ? '(none)' : SONG.instPrefix, arrows: false});
			rows.push({label: 'Voices prefix', value: SONG.vocPrefix == '' ? '(none)' : SONG.vocPrefix, arrows: false});
			for (i in 0...SONG.vocs.length ?? 0)
				rows.push({
					label: 'Voice ' + (i + 1),
					value: SONG.vocs[i] == '' ? '(empty)' : SONG.vocs[i],
					arrows: false,
					buttons: ['Remove']
				});
			rows.push({label: '+ Add voice file', value: '', wide: true});

			footer = 'Click a value to type it. Inst/voices prefix is prepended to the file path when loading.';
			if (prompt.active)
				footer = prompt.label + ': ' + prompt.text + '_    (Enter: accept, Esc: cancel)';

			panel.show('AUDIO', 'Configure audio files for this song.', rows, selected, footer);
		} else if (panelMode == 'pick') {
			rows.push({
				label: '< Back',
				value: '',
				wide: true,
				dim: true
			});
			var last:Int = Std.int(Math.min(pickItems.length, pickOffset + PICK_VISIBLE));
			for (i in pickOffset...last)
				rows.push({label: (pickItems[i] == pickCurrent ? '* ' : '   ') + pickItems[i], value: '', wide: true});

			selected = pickIndex < 0 ? 0 : pickIndex - pickOffset + 1;
			footer = 'Showing ${pickOffset + 1}-$last of ${pickItems.length}. Mouse wheel or Up/Down to scroll.';
			panel.show(pickTitle.toUpperCase(), 'Click one to choose it. Esc goes back.', rows, selected, footer);
		}
	}
}
