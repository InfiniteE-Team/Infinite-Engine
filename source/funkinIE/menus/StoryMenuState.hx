package funkinIE.menus;

import sys.FileSystem;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import core.config.SaveScore;
import core.rhythm.DiffsUtils;
import funkinIE.game.PlayStateConfig;
import core.graphics.sprites.FunkinSprite;
import flixel.tweens.FlxTween.FlxTweenType;
import flixel.group.FlxGroup.FlxTypedGroup;

class StoryMenuState extends MusicBeatState {
	var weeks:Array<core.schema.data.menus.storymenu.WeekData> = [];

	public static var stickerPackStory:String = 'default';
	public static var weeksCache:Array<core.schema.data.menus.storymenu.WeekData> = null;

	public static var curWeek:Int = 0;

	var acceptOption:Bool = false;

	var scoreText:FlxText;
	var descriptionText:FlxText;

	var charGroup:FlxTypedGroup<funkinIE.menus.objects.WeekCharacter>;
	var bg:flixel.FlxSprite;

	var weekBanner:FunkinSprite;

	var tracksTitleText:FlxText;
	var tracksGroup:FlxTypedGroup<FlxText>;

	var arrowLeft:FunkinSprite;
	var arrowRight:FunkinSprite;

	var diffSprite:FunkinSprite;
	var diffLeft:FunkinSprite;
	var diffRight:FunkinSprite;

	public static var curDiff:Int = 0;

	var noWeeksText:FlxText;

	public function new() {
		super();
	}

	override public function create() {
		super.create();

		stickerPackStory = 'default';

		#if HSCRIPT_ALLOWED
		initScript();
		script.executeAll();
		script.call("onCreate", []);
		#end

		#if DISCORD_ALLOWED
		core.api.DiscordAPI.instance.setPresence({
			state: "In the Menu",
			details: "Infinite Engine",
			largeImageKey: "icon"
		});
		#end

		MasterAudio.playMusic(Paths.getPath('menus/freakyMenu/freakyMenu', 'music'), 0.6, 102);

		loadAllWeeks();

		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onCreateCancel", []))
			return;
		#end

		buildBackground();
		buildTopBar();
		buildCharArea();
		buildWeekBanner();
		buildTracksPanel();

		if (weeks.length == 0) {
			buildNoWeeksWarning();
		} else {
			buildArrows();
			buildDiffSelector();
			refreshWeek(false);
			refreshDiff();
		}

		#if HSCRIPT_ALLOWED
		script.call("postCreate", []);
		#end
	}

	function buildBackground() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildBackgroundCancel", []))
			return;
		#end
		bg = new flixel.FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.WHITE);
		bg.color = 0xFFDCC202;
		add(bg);

		var topBar = new flixel.FlxSprite().makeGraphic(FlxG.width, 70, FlxColor.BLACK);
		add(topBar);

		var bottomPanel = new flixel.FlxSprite().makeGraphic(FlxG.width, 275, FlxColor.BLACK);
		bottomPanel.y = FlxG.height / 2 + 125;
		add(bottomPanel);
	}

	var targetScore:Float = 0;

	function buildTopBar() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildTopBarCancel", []))
			return;
		#end
		scoreText = new FlxText(10, 17, FlxG.width * 0.5, "LEVEL SCORE: 0");
		scoreText.setFormat(Paths.getPath('vcr.ttf', 'font'), 40, FlxColor.WHITE, "left");
		scoreText.antialiasing = SaveData.data.antialiasing;
		scoreText.scrollFactor.set(0, 0);
		add(scoreText);

		descriptionText = new FlxText(0, 17, FlxG.width - 10, "");
		descriptionText.setFormat(Paths.getPath('vcr.ttf', 'font'), 40, 0xFF878787, "right");
		descriptionText.antialiasing = SaveData.data.antialiasing;
		descriptionText.scrollFactor.set(0, 0);
		add(descriptionText);
	}

	function buildCharArea() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildCharAreaCancel", []))
			return;
		#end

		charGroup = new FlxTypedGroup<funkinIE.menus.objects.WeekCharacter>();
		add(charGroup);
	}

	function buildWeekBanner() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildWeekBannerCancel", []))
			return;
		#end
		weekBanner = new FunkinSprite(0, 0, true);
		weekBanner.antialiasing = SaveData.data.antialiasing;
		weekBanner.scrollFactor.set(0, 0);
		add(weekBanner);
	}

	function buildTracksPanel() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildTracksPanelCancel", []))
			return;
		#end
		tracksTitleText = new FlxText(-470, FlxG.height * 0.725, FlxG.width, "TRACKS");
		tracksTitleText.setFormat(Paths.getPath('vcr.ttf', 'font'), 30, 0xFFD93939, "center");
		tracksTitleText.antialiasing = SaveData.data.antialiasing;
		tracksTitleText.scrollFactor.set(0, 0);
		add(tracksTitleText);

		tracksGroup = new FlxTypedGroup<FlxText>();
		for (i in 0...10) {
			var t = new FlxText(-470, 0, FlxG.width, "");
			t.setFormat(Paths.getPath('vcr.ttf', 'font'), 22, 0xFFD93939, "center");
			t.antialiasing = SaveData.data.antialiasing;
			t.scrollFactor.set(0, 0);
			t.visible = false;
			tracksGroup.add(t);
		}
		add(tracksGroup);
	}

	function buildArrows() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildArrowsCancel", []))
			return;
		#end

		arrowLeft = new FunkinSprite(0, 0, true);
		arrowLeft.frames = Paths.getPath('menus/storymenu/ui/arrows', 'animated');
		arrowLeft.addAnim('idle', 'leftIdle', 24, true);
		arrowLeft.addAnim('confirm', 'leftConfirm', 24, false);
		arrowLeft.playAnim('idle');
		arrowLeft.x = FlxG.width / 2 - arrowLeft.width / 2;
		arrowLeft.angle = 90;
		arrowLeft.y = -10;
		arrowLeft.scrollFactor.set(0, 0);
		arrowLeft.antialiasing = SaveData.data.antialiasing;
		arrowLeft.visible = false;
		add(arrowLeft);

		arrowRight = new FunkinSprite(0, 0, true);
		arrowRight.frames = Paths.getPath('menus/storymenu/ui/arrows', 'animated');
		arrowRight.addAnim('idle', 'rightIdle', 24, true);
		arrowRight.addAnim('confirm', 'rightConfirm', 24, false);
		arrowRight.playAnim('idle');
		arrowRight.x = FlxG.width / 2 - arrowRight.width / 2;
		arrowRight.y = FlxG.height - arrowRight.height - 20;
		arrowRight.angle = 90;
		arrowRight.scrollFactor.set(0, 0);
		arrowRight.antialiasing = SaveData.data.antialiasing;
		arrowRight.visible = false;
		add(arrowRight);

		if (weeks.length > 0)
			arrowRight.visible = arrowLeft.visible = true;

		#if HSCRIPT_ALLOWED
		script.call('postWeekArrows', []);
		#end
	}

	function buildDiffSelector() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onBuildDiffSelectorCancel", []))
			return;
		#end

		diffLeft = new FunkinSprite(0, 0, true);
		diffLeft.frames = Paths.getPath('menus/storymenu/ui/arrows', 'animated');
		diffLeft.addAnim('idle', 'leftIdle', 24, true);
		diffLeft.addAnim('confirm', 'leftConfirm', 24, false);
		diffLeft.playAnim('idle');
		diffLeft.scale.set(0.55, 0.55);
		diffLeft.updateHitbox();
		diffLeft.scrollFactor.set(0, 0);
		diffLeft.antialiasing = SaveData.data.antialiasing;
		add(diffLeft);

		diffSprite = new FunkinSprite(0, 0, true);
		diffSprite.antialiasing = SaveData.data.antialiasing;
		diffSprite.scrollFactor.set(0, 0);
		add(diffSprite);

		diffRight = new FunkinSprite(0, 0, true);
		diffRight.frames = Paths.getPath('menus/storymenu/ui/arrows', 'animated');
		diffRight.addAnim('idle', 'rightIdle', 24, true);
		diffRight.addAnim('confirm', 'rightConfirm', 24, false);
		diffRight.playAnim('idle');
		diffRight.scale.set(0.55, 0.55);
		diffRight.updateHitbox();
		diffRight.scrollFactor.set(0, 0);
		diffRight.antialiasing = SaveData.data.antialiasing;
		add(diffRight);
	}

	function buildNoWeeksWarning() {
		noWeeksText = new FlxText(0, FlxG.height / 2 - 35, FlxG.width, "¡Not exists weeks! — Create your data in 'menus/storymenu/weeks/'");
		noWeeksText.setFormat(Paths.getPath('5by7_b.ttf', 'font'), 24, 0xFFFFB2B2, "center");
		noWeeksText.setBorderStyle(FlxTextBorderStyle.OUTLINE, FlxColor.BLACK, 2, 1);
		noWeeksText.antialiasing = SaveData.data.antialiasing;
		noWeeksText.alpha = 0;
		noWeeksText.scrollFactor.set(0, 0);
		add(noWeeksText);

		FlxTween.tween(noWeeksText, {alpha: 1}, 1, {type: FlxTweenType.PINGPONG});
	}

	function loadAllWeeks():Void {
		if (weeksCache != null) {
			weeks = weeksCache.copy();
			return;
		}

		#if V_SLICE_SUPPORT
		if (modding.vslice.VSlice.isActive()) {
			for (week in modding.vslice.VSliceSongs.weeks())
				weeks.push(week);
		} else {
		#end
			var resolved = Paths.getPath('menus/storymenu/weeks');
			if (resolved == null || !Paths.exists(resolved))
				return;

			for (file in FileSystem.readDirectory(resolved)) {
				if (!file.endsWith('.json'))
					continue;
				var data:core.schema.data.menus.storymenu.WeekData = FormatJson.readJson(Paths.getPath('menus/storymenu/weeks/$file'));
				if (data != null)
					weeks.push(data);
			}
		#if V_SLICE_SUPPORT
		}
		#end
		weeks.sort((a, b) -> a.priority - b.priority);
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("postLoadAllWeeksCancel", []))
			return;
		#end
		weeksCache = weeks.copy();
	}

	function refreshWeek(animate:Bool = true) {
		if (weeks.length == 0)
			return;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onRefreshWeekCancel", []))
			return;
		#end

		var data = weeks[curWeek];

		var totalScore:Int = 129494;
		if (data.songs != null) {
			for (song in data.songs) {
				@:privateAccess
				var save:Null<Int> = SaveScore.getScore(song.song, curDiff);
				var score:Int = save != null ? save : 0;
				totalScore += score;
			}
		}
		targetScore = totalScore;

		descriptionText.text = data.description != null ? data.description : "";

		bg.color = data.color != null ? FlxColor.fromString(data.color) : 0xFFDCC202;

		charGroup.clear();
		if (data.charProps != null) {
			for (i in 0...data.charProps.length) {
				var ch = new funkinIE.menus.objects.WeekCharacter(0, 0, null, data.charProps[i]);
				ch.ID = i;
				charGroup.add(ch);
			}
		} else if (data.chars != null) {
			var totalChars = data.chars.length;
			var spacing = 350;
			var startX = (FlxG.width / 2) - ((totalChars - 1) * spacing / 2) - 150;
			for (i in 0...totalChars) {
				var ch = new funkinIE.menus.objects.WeekCharacter(startX + i * spacing, 100, data.chars[i]);
				ch.ID = i;
				charGroup.add(ch);
			}
		}

		if (data.weekGraphic != null && data.weekGraphic != "") {
			var bannerPath = Paths.getPath('menus/storymenu/weeks/' + data.weekGraphic, 'image') ?? Paths.getPath(data.weekGraphic, 'image');
			if (bannerPath != null && Paths.exists(bannerPath)) {
				weekBanner.loadGraphic(bannerPath);
			} else {
				weekBanner.loadGraphic(Paths.getPath('menus/storymenu/weeks/week1', 'image'));
			}
		} else {
			weekBanner.loadGraphic(Paths.getPath('menus/storymenu/weeks/week1', 'image'));
		}
		weekBanner.screenCenter(X);
		weekBanner.y = FlxG.height / 2 + 150;

		var songs = data.songs != null ? data.songs : [];
		var members = tracksGroup.members;
		for (i in 0...members.length) {
			var t = members[i];
			if (i < songs.length) {
				t.text = songs[i].song != null ? songs[i].song.toUpperCase() : "???";
				t.y = FlxG.height * 0.78 + i * 30;
				t.visible = true;
			} else {
				t.visible = false;
			}
		}

		if (animate) {
			weekBanner.alpha = 0;
			FlxTween.tween(weekBanner, {alpha: 1}, 0.2, {ease: FlxEase.cubeOut});
		}
	}

	var intendedScore:Float = 0;

	function getScore(score:Float, ?elapsed:Float):String {
		if (elapsed == null)
			elapsed = FlxG.elapsed;
		intendedScore = flixel.math.FlxMath.lerp(intendedScore, score, flixel.math.FlxMath.bound(elapsed * 20, 0, 1));
		var displayScore:String = InfiniteUtil.formatNumber(Math.round(intendedScore));
		return displayScore;
	}

	function refreshDiff() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onRefreshDiffCancel", []))
			return;
		#end

		if (weeks.length == 0)
			return;

		DiffsUtils.getDifficulty(weeks[curWeek].songs[0].song);

		if (curDiff >= DiffsUtils.difficulties.length)
			curDiff = DiffsUtils.difficulties.length - 1;
		if (curDiff < 0)
			curDiff = 0;

		var diffName = DiffsUtils.difficulties[curDiff].toLowerCase();
		var diffPath = Paths.getPath('menus/storymenu/difficulties/$diffName', 'image');
		if (diffPath != null && Paths.exists(diffPath))
			diffSprite.loadGraphic(diffPath);
		else
			diffSprite.makeGraphic(100, 40, FlxColor.TRANSPARENT);

		var centerX = FlxG.width / 2;
		var panelY = FlxG.height / 2 + 155;

		diffSprite.x = FlxG.width * 0.72;
		diffSprite.y = panelY;

		diffLeft.x = diffSprite.x - diffLeft.width - 10;
		diffLeft.y = diffSprite.y + (diffSprite.height / 2) - (diffLeft.height / 2);

		diffRight.x = diffSprite.x + diffSprite.width + 10;
		diffRight.y = diffLeft.y;

		if (weeks.length > 0) {
			var data = weeks[curWeek];
			var totalScore:Int = 0;
			if (data.songs != null) {
				for (song in data.songs) {
					@:privateAccess
					var save:Null<Int> = SaveScore.getScore(song.song, curDiff);
					var score:Int = save != null ? save : 0;
					totalScore += score;
				}
			}
			targetScore = totalScore;
		}
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onUpdateCancel", [elapsed]))
			return;
		#end

		scoreText.text = 'LEVEL SCORE: ' + getScore(targetScore);

		if (acceptOption)
			return;

		handleInput();

		if (Controls.BACK) {
			acceptOption = true;
			MasterAudio.playSFX(Paths.getPath('menus/cancelMenu', 'sound'));
			modding.scripting.types.ScriptClass.switchState('MainMenuState');
		}

		#if HSCRIPT_ALLOWED
		if (script.hasScripts)
			script.call("postUpdate", [elapsed]);
		#end
	}

	function handleInput() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onHandleInputCancel", []))
			return;
		#end

		if (weeks.length == 0)
			return;

		if (Controls.UI_UP && curWeek > 0) {
			arrowLeft.animation.play('confirm', true);
			arrowLeft.animation.onFinish.addOnce(_ -> {
				arrowLeft.animation.play('idle');
			});
			curWeek--;
			refreshWeek();
			refreshDiff();
		} else if (Controls.UI_DOWN && curWeek < weeks.length - 1) {
			arrowRight.animation.play('confirm', true);
			arrowRight.animation.onFinish.addOnce(_ -> {
				arrowRight.animation.play('idle');
			});
			curWeek++;
			refreshWeek();
			refreshDiff();
		}

		if (Controls.UI_LEFT || Controls.UI_RIGHT) {
			var dir = Controls.UI_LEFT ? -1 : 1;
			curDiff += dir;
			if (curDiff < 0)
				curDiff = DiffsUtils.difficulties.length - 1;
			if (curDiff >= DiffsUtils.difficulties.length)
				curDiff = 0;

			var arrow = dir < 0 ? diffLeft : diffRight;
			arrow.animation.play('confirm', true);
			arrow.animation.onFinish.addOnce(_ -> {
				arrow.animation.play('idle');
			});

			refreshDiff();
		}

		if (Controls.ACCEPT) {
			acceptOption = true;
			startWeek();
		}
	}

	function startWeek() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onStartWeekCancel", []))
			return;
		#end

		var data = weeks[curWeek];
		if (data.songs == null || data.songs.length == 0) {
			acceptOption = false;
			return;
		}

		var midChar:funkinIE.menus.objects.WeekCharacter = null;
		for (char in charGroup.members) {
			if (char != null && char.ID == 1) {
				midChar = char;
				break;
			}
		}

		if (midChar == null && charGroup.members.length > 0)
			midChar = charGroup.members[0];

		if (midChar != null && midChar.existsAnim('confirm'))
			midChar.acceptWeek();

		MasterAudio.playSFX(Paths.getPath('menus/confirmMenu', 'sound'));
		if (SaveData.data.flashingLights)
			FlxG.camera.flash(0xFFFFFFFF, 0.4);

		PlayStateConfig.isStoryMode = true;
		PlayStateConfig.curWeek = curWeek;
		PlayStateConfig.storyWeekName = data.week;
		PlayStateConfig.storyScore = 0;
		PlayStateConfig.storyPlaylist = [for (s in data.songs) s.song];

		stickerPackStory = data.stickerPack ?? 'default';
		new FlxTimer().start(1, function(_) {
			var firstSong = PlayStateConfig.storyPlaylist[0];
			PlayStateConfig.storyPlaylist.shift();
			MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(firstSong, curDiff));
		});
	}

	override public function beatHit(beat:Float) {
		super.beatHit(beat);

		for (item in charGroup.members) {
			if (item != null && item.alive) {
				if (!acceptOption || item.ID != 1) {
					item.dance();
				}
			}
		}
	}

	override public function destroy() {
		super.destroy();

		weeks = null;
		charGroup = null;
		tracksGroup = null;
	}
}
