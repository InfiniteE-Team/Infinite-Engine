package funkinIE.menus;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.math.FlxMath;
import flixel.util.FlxTimer;
import core.config.SaveScore;
import core.rhythm.DiffsUtils;
import flixel.tweens.FlxTween;
import core.graphics.sprites.FunkinSprite;
import funkinIE.game.objects.sprites.Icon;
import flixel.addons.display.FlxBackdrop;
import funkinIE.menus.objects.CardFreeplay;
import core.schema.data.song.SongConfig;

class FreeplayState extends MusicBeatState {
	public static var curSelected:Int = 0;
	public static var stickerPackFreeplay:String = 'default';
	public static var cachedInstance:FreeplayState = null;

	var bg:FlxBackdrop;
	var buildings:FlxBackdrop;

	var songs:Array<CardFreeplay> = [];
	var icons:Array<Icon> = [];
	var freeplayData:core.schema.data.menus.FreeplayData;

	var album:FunkinSprite;

	static final ALBUM_WINDOW:Array<Int> = [80, 50, 642, 595];

	var disk:FunkinSprite;

	var artistTxt:FlxText;
	var artistSprite:FlxSprite;

	// song score & lerp variables
	var scoreTxt:FlxText;
	var scoreSprite:FlxSprite;

	var songScore:Int = 213991;
	var intendedScore:Int = 0;

	var box:FlxSprite;

	// difficulty
	public static var curDiff:Int = 0;

	var diffTxt:FlxSprite;
	var leftArrow:FlxSprite;
	var rightArrow:FlxSprite;

	var acceptOption:Bool = false;

	var camFollow:flixel.FlxObject;

	var currentAlbumPath:String = null;

	var charDataCache:Map<String, Dynamic> = new Map();

	var musicTimer:FlxTimer = null;

	public var prebuilt:Bool = false;

	var prePhase:Int = 0;

	public function new() {
		super();
	}

	// prevent crash when there are no songs... - JloorDev
	inline function hasSongs():Bool
		return freeplayData != null && freeplayData.songData != null && freeplayData.songData.length > 0;

	override public function create() {
		super.create();

		stickerPackFreeplay = 'default';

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

		core.audio.MasterAudio.playMenu(Paths.getPath('menus/freakyMenu/freakyMenu', 'music'), 0.6, 102);

		freeplayData = modding.vslice.VSlice.isActive() ? modding.vslice.VSliceSongs.freeplay() : FormatJson.readJson(Paths.getPath('game/songs/listSong',
			'json'));

		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onCreateCancel", []))
			return;
		#end

		bg = new FlxBackdrop(Paths.getPath('menus/freeplay/bg', 'image'), flixel.util.FlxAxes.X);
		bg.antialiasing = SaveData.data.antialiasing;
		bg.scale.set(0.25, 0.25);
		bg.scrollFactor.set(0, 0);
		bg.updateHitbox();
		bg.screenCenter();
		bg.velocity.set(-50, 0);
		add(bg);

		camFollow = new flixel.FlxObject(100, 150, 1, 1);
		add(camFollow);

		FlxG.camera.follow(camFollow, flixel.FlxCamera.FlxCameraFollowStyle.LOCKON, 0.08);

		buildings = new FlxBackdrop(Paths.getPath('menus/freeplay/buildings', 'image'), flixel.util.FlxAxes.X);
		buildings.antialiasing = SaveData.data.antialiasing;
		buildings.scale.set(0.25, 0.25);
		buildings.scrollFactor.set(0, 0);
		buildings.updateHitbox();
		buildings.screenCenter();
		buildings.velocity.set(-150, 0);
		add(buildings);

		if (hasSongs()) {
			for (i in 0...freeplayData.songData.length) {
				var card:CardFreeplay = new CardFreeplay(220 - (i * 60), 30 + (i * 200), i);
				songs.push(card);
				add(card);

				var iconName:String = freeplayData.songData[i].icon;
				var charData = charDataCache.get(iconName);
				if (charData == null) {
					charData = modding.vslice.VSliceCharacters.readCharacter(Paths.getPath('game/characters/$iconName/$iconName', 'json'));
					charDataCache.set(iconName, charData);
				}

				var icon:Icon = new Icon(false, charData, iconName);
				if (icon != null) {
					icon.scale.set(0.48 * icon.baseScale, 0.48 * icon.baseScale);
					icon.updateHitbox();
					icon.alpha = 0.7;
					icon.x = card.x - icon.width + 165;
					icon.y = card.y / 2 + 60 + (i * 100);
					icon.ID = i;
					icons.push(icon);
					add(icon);
				}

				card.createCard(FlxG.width / 2 + (i * 200), FlxG.height / 2 - 100, SongConfig.getSongName(freeplayData.songData[i].song), i);
			}
			charDataCache.clear();

			box = new FlxSprite(700, 0).loadGraphic(Paths.getPath('menus/freeplay/leftBarBFGF', 'image'));
			box.scrollFactor.set(0, 0);
			add(box);

			artistTxt = new FlxText(0, 0, 590, '??');
			artistTxt.setFormat(Paths.getPath('Funkin.otf', 'font'), 42, 0xFFFFE7E7, "center");
			artistTxt.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 3, 1);
			artistTxt.antialiasing = SaveData.data.antialiasing;
			artistTxt.scrollFactor.set(0, 0);
			add(artistTxt);

			artistSprite = new FlxSprite(910, 459);
			artistSprite.frames = Paths.getPath('menus/freeplay/Artist', 'animated');
			artistSprite.animation.addByPrefix('idle', 'idle', 24, true);
			artistSprite.animation.play('idle');
			artistSprite.scrollFactor.set(0, 0);
			artistSprite.scale.set(0.25, 0.25);
			artistSprite.updateHitbox();
			artistSprite.antialiasing = SaveData.data.antialiasing;
			add(artistSprite);

			scoreTxt = new FlxText(0, 10, 0, '0');
			scoreTxt.setFormat(Paths.getPath('Funkin.otf', 'font'), 42, 0xFFFFE7E7, "center");
			scoreTxt.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 3, 1);
			scoreTxt.antialiasing = SaveData.data.antialiasing;
			scoreTxt.scrollFactor.set(0, 0);
			add(scoreTxt);

			scoreSprite = new FlxSprite(910, 519);
			scoreSprite.frames = Paths.getPath('menus/freeplay/Score Free Play', 'animated');
			scoreSprite.animation.addByPrefix('idle', 'idle', 24, true);
			scoreSprite.animation.play('idle');
			scoreSprite.scrollFactor.set(0, 0);
			scoreSprite.scale.set(0.25, 0.25);
			scoreSprite.updateHitbox();
			scoreSprite.antialiasing = SaveData.data.antialiasing;
			add(scoreSprite);

			diffTxt = new FlxSprite(950, scoreTxt.y + scoreTxt.height);
			diffTxt.frames = Paths.getPath('menus/freeplay/diffs/hard', 'animated');
			diffTxt.animation.addByPrefix('idle', 'idle', 24, true);
			diffTxt.animation.play('idle');
			diffTxt.scale.set(0.25, 0.25);
			diffTxt.updateHitbox();
			diffTxt.antialiasing = SaveData.data.antialiasing;
			diffTxt.scrollFactor.set(0, 0);
			add(diffTxt);

			leftArrow = new FlxSprite();
			leftArrow.frames = Paths.getPath('menus/freeplay/Arrow Left', 'animated');
			leftArrow.animation.addByPrefix('idle', 'idle', 24, true);
			leftArrow.animation.play('idle');
			leftArrow.scale.set(0.5, 0.5);
			leftArrow.updateHitbox();
			leftArrow.antialiasing = SaveData.data.antialiasing;
			leftArrow.scrollFactor.set(0, 0);
			add(leftArrow);

			rightArrow = new FlxSprite();
			rightArrow.frames = Paths.getPath('menus/freeplay/Arrow Right', 'animated');
			rightArrow.animation.addByPrefix('idle', 'idle', 24, true);
			rightArrow.animation.play('idle');
			rightArrow.scale.set(0.5, 0.5);
			rightArrow.updateHitbox();
			rightArrow.antialiasing = SaveData.data.antialiasing;
			rightArrow.scrollFactor.set(0, 0);
			add(rightArrow);

			artistTxt.x = FlxG.width * 0.75;
			artistTxt.y = FlxG.height * 0.645;

			artistSprite.x = artistTxt.x - 80;
			artistSprite.y = artistTxt.y - 10;

			scoreTxt.x = 1025;
			scoreTxt.y = FlxG.height * 0.725;

			diffTxt.y = 40;

			album = new FunkinSprite(0, 140, true);
			album.loadGraphic(Paths.getPath('menus/freeplay/albums/placeholder', 'image'));
			album.antialiasing = SaveData.data.antialiasing;
			album.scrollFactor.set(0, 0);
			album.scale.set(1.2, 1.2);
			album.updateHitbox();
			add(album);

			disk = new FunkinSprite(0, 100, true);
			disk.loadGraphic(Paths.getPath('menus/freeplay/OST SUPPORT', 'image'));
			disk.antialiasing = SaveData.data.antialiasing;
			disk.scrollFactor.set(0, 0);
			disk.scale.set(0.5, 0.5);
			disk.updateHitbox();
			disk.y = 90;
			disk.x = FlxG.width * 0.96 - disk.width;
			add(disk);

			if (curSelected >= freeplayData.songData.length)
				curSelected = 0;
			if (curSelected < 0)
				curSelected = 0;
		} else {
			var noExists = new FlxText(0, FlxG.height / 2 - 35, FlxG.width, "There are no songs! - Create your music list in 'game/songs/listSong.json'");
			noExists.setFormat(Paths.getPath('5by7_b.ttf', 'font'), 24, 0xFFFFB2B2, "center");
			noExists.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
			noExists.antialiasing = SaveData.data.antialiasing;
			noExists.alpha = 0;
			noExists.scrollFactor.set(0, 0);
			add(noExists);

			FlxTween.tween(noExists, {alpha: 1}, 1, {type: FlxTweenType.PINGPONG});
		}

		#if HSCRIPT_ALLOWED
		script.call("postCreate", []);
		#end

		var totalHeight:Float = hasSongs() ? (freeplayData.songData.length * 200) + 400 : FlxG.height;
		var totalWidth:Float = hasSongs() ? FlxG.width + freeplayData.songData.length * 50 + 200 : FlxG.width;
		FlxG.camera.setScrollBoundsRect(-totalWidth, 0, totalWidth * 2, totalHeight, true);

		changeSelection();
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		if (songScore != intendedScore) {
			var newScore = Math.floor(FlxMath.lerp(songScore, intendedScore, FlxMath.bound(elapsed * 16, 0, 1)));
			if (newScore == songScore)
				newScore = intendedScore;
			songScore = newScore;
			if (hasSongs())
				scoreTxt.text = InfiniteUtil.formatNumber(songScore);
		}

		if (acceptOption)
			return;

		if (hasSongs()) {
			updateMouse();
			if (freeplayData.songData.length > 1) {
				if (Controls.UI_UP)
					changeSelection(-1);
				if (Controls.UI_DOWN)
					changeSelection(1);
			}

			if (Controls.ACCEPT)
				acceptSong();
		}

		if (DiffsUtils.difficulties.length > 0) {
			if (Controls.UI_LEFT)
				changeDifficulty(-1);
			if (Controls.UI_RIGHT)
				changeDifficulty(1);
		}

		if (core.ConfigMain.globalData.developerMode) {
			if (FlxG.keys.justPressed.N)
				modding.editors.GameplayEditor.openNew();

			if (FlxG.keys.justPressed.E && hasSongs()) {
				acceptOption = true;
				var diffName:String = DiffsUtils.difficulties.length > 0 ? DiffsUtils.difficulties[curDiff] : 'normal';
				modding.editors.GameplayEditor.open(freeplayData.songData[curSelected].song, diffName);
			}
		}

		if (Controls.BACK) {
			#if HSCRIPT_ALLOWED
			script.call("onBack", []);
			#end
			acceptOption = true;
			modding.scripting.types.ScriptClass.switchState('MainMenuState');
		}

		for (icon in icons) {
			if (icon.scale.x > 0.48 * icon.baseScale) {
				icon.scale.x = FlxMath.lerp(icon.scale.x, 0.48 * icon.baseScale, elapsed * 12);
				icon.scale.y = FlxMath.lerp(icon.scale.y, 0.48 * icon.baseScale, elapsed * 12);
			}
		}

		#if HSCRIPT_ALLOWED
		if (script.hasScripts)
			script.call("postUpdate", [elapsed]);
		#end
	}

	function acceptSong():Void {
		if (!hasSongs() || acceptOption)
			return;

		acceptOption = true;
		FlxG.sound.play(Paths.getPath('menus/confirmMenu', 'sound'));
		if (SaveData.data.flashingLights)
			FlxG.camera.flash(0xFFFFFFFF, 0.4);

		var songSelected:String = freeplayData.songData[curSelected].song;

		funkinIE.game.PlayStateConfig.isStoryMode = false;

		#if HSCRIPT_ALLOWED
		script.call("onAccept", []);
		#end

		stickerPackFreeplay = freeplayData.songData[curSelected].stickerPack ?? 'default';
		new FlxTimer().start(1, function(tmr:FlxTimer) {
			MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(songSelected, curDiff));
		});
	}

	function updateMouse():Void {
		if (FlxG.mouse == null)
			return;

		if (freeplayData.songData.length > 1 && FlxG.mouse.wheel != 0)
			changeSelection(FlxG.mouse.wheel > 0 ? -1 : 1);

		if (DiffsUtils.difficulties.length > 0 && FlxG.mouse.justPressed) {
			if (leftArrow != null && FlxG.mouse.overlaps(leftArrow)) {
				changeDifficulty(-1);
				return;
			}
			if (rightArrow != null && FlxG.mouse.overlaps(rightArrow)) {
				changeDifficulty(1);
				return;
			}
		}

		for (card in songs) {
			if (card == null)
				continue;

			if (FlxG.mouse.overlaps(card)) {
				if (FlxG.mouse.justPressed) {
					if (curSelected == card.ID)
						acceptSong();
					else {
						var diff:Int = card.ID - curSelected;
						changeSelection(diff);
					}
					break;
				}
			}
		}
	}

	function changeDifficulty(change:Int = 0):Void {
		if (!hasSongs())
			return;

		#if HSCRIPT_ALLOWED
		script.call("onChangeDifficulty", [change]);
		#end

		curDiff += change;

		if (curDiff < 0)
			curDiff = DiffsUtils.difficulties.length - 1;
		if (curDiff >= DiffsUtils.difficulties.length)
			curDiff = 0;

		DiffsUtils.getDifficulty(freeplayData.songData[curSelected].song);

		curDiff = flixel.math.FlxMath.minInt(curDiff, DiffsUtils.difficulties.length - 1);

		if (diffTxt != null) {
			diffTxt.frames = Paths.getPath('menus/freeplay/diffs/' + DiffsUtils.difficulties[curDiff], 'animated');
			diffTxt.x = FlxG.width - diffTxt.width / 2 - 60;
			diffTxt.animation.addByPrefix('idle', 'idle', 24, true);
			diffTxt.animation.play('idle');
		}

		if (leftArrow != null) {
			leftArrow.x = diffTxt.x - leftArrow.width - 20;
			leftArrow.y = diffTxt.y + (diffTxt.height / 2) - (leftArrow.height / 2) - 65;
		}

		if (rightArrow != null) {
			rightArrow.x = diffTxt.x + diffTxt.width - 350;
			rightArrow.y = diffTxt.y + (diffTxt.height / 2) - (rightArrow.height / 2) - 65;
		}

		updateScore();

		changeMusic();

		#if HSCRIPT_ALLOWED
		script.call("postChangeDifficulty", [change]);
		#end
	}

	function changeMusic():Void {
		if (!hasSongs())
			return;

		if (musicTimer != null) {
			musicTimer.cancel();
			musicTimer = null;
		}

		musicTimer = new FlxTimer().start(0.15, function(_) {
			musicTimer = null;
			var songSelected:String = freeplayData.songData[curSelected].song;
			var bpm:Float = freeplayData.songData[curSelected].bpm;
			var diffName:String = DiffsUtils.difficulties.length > 0 ? DiffsUtils.difficulties[curDiff] : '';
			if (songSelected != null) {
				var diffInstPath = Paths.getPath('game/songs/$songSelected/audio/Inst-$diffName',
					'music') ?? Paths.getPath('songs/$songSelected/Inst-$diffName.ogg');
				var genericInstPath = Paths.getPath('game/songs/$songSelected/audio/Inst.ogg') ?? Paths.getPath('songs/$songSelected/Inst.ogg');

				var instPath = (diffName != '' && Paths.exists(diffInstPath)) ? diffInstPath : genericInstPath;

				core.audio.MasterAudio.playMenu(instPath, 0.6, bpm);
			}

			#if HSCRIPT_ALLOWED
			script.call("onChangeMusic", []);
			#end
		});
	}

	function changeSelection(?change:Int = 0):Void {
		if (!hasSongs())
			return;

		#if HSCRIPT_ALLOWED
		script.call("onChangeSelection", [change]);
		#end

		curSelected += change;

		FlxG.sound.play(Paths.getPath('menus/scrollMenu', 'sound'));

		if (curSelected < 0)
			curSelected = freeplayData.songData.length - 1;
		if (curSelected >= freeplayData.songData.length)
			curSelected = 0;

		for (item in songs) {
			if (item.ID == curSelected) {
				item.alpha = 1.0;
				item.card?.animation.play('selected');
				item.black?.animation.play('selected');
			} else {
				item.alpha = 0.6;
				item.card?.animation.play('idle');
				item.black?.animation.play('idle');
			}
		}

		for (item in icons) {
			if (item.ID == curSelected)
				item.alpha = 0.7;
			else
				item.alpha = 0.6;
		}

		if (artistTxt != null && artistSprite != null) {
			artistTxt.text = freeplayData.songData[curSelected].artist ?? '??';
			artistTxt.fieldWidth = 0;
			artistTxt.x = artistSprite.x + artistSprite.width + 10;
			artistTxt.y = artistSprite.y + (artistSprite.height / 2) - (artistTxt.height / 2);
		}

		updateScore();

		if (album != null) {
			var albumName = freeplayData.songData[curSelected].album;
			var albumPath = albumName == null ? null : Paths.getPath(albumName.indexOf('/') >= 0 ? albumName : 'menus/freeplay/albums/' + albumName, 'image');
			if (albumPath == null)
				albumPath = Paths.getPath('menus/freeplay/albums/placeholder', 'image');
			if (albumPath != currentAlbumPath) {
				currentAlbumPath = albumPath;
				album.loadGraphic(albumPath);
				var sx = disk != null ? disk.scale.x : 0.5;
				var sy = disk != null ? disk.scale.y : 0.5;
				album.setGraphicSize(Std.int(ALBUM_WINDOW[2] * sx), Std.int(ALBUM_WINDOW[3] * sy));
				album.updateHitbox();
				album.x = (disk != null ? disk.x : FlxG.width * 0.96 - 370) + ALBUM_WINDOW[0] * sx;
				album.y = (disk != null ? disk.y : 90) + ALBUM_WINDOW[1] * sy;
			}
		}

		var globalCardX = 220 - (curSelected * 60);
		var globalCardY = 30 + (curSelected * 200);

		var refCard = songs.length > 0 ? songs[0] : null;
		var cardWidth = refCard != null ? refCard.width : 300;
		var cardHeight = refCard != null ? refCard.height : 150;

		camFollow.x = globalCardX + (cardWidth / 2) + (FlxG.width * 0.15);
		camFollow.y = globalCardY + (cardHeight / 2) + (FlxG.height * 0.15);

		changeDifficulty(0);

		#if HSCRIPT_ALLOWED
		script.call("postChangeSelection", [change]);
		#end
	}

	function updateScore():Void {
		if (!hasSongs())
			return;

		@:privateAccess
		var saved:Null<Int> = SaveScore.getScore(freeplayData.songData[curSelected].song, curDiff);
		intendedScore = saved ?? 0;

		if (intendedScore == 0) {
			songScore = 0;
			scoreTxt.text = '0';
		}
	}

	override function beatHit(beat:Float) {
		super.beatHit(beat);
		for (icon in icons) {
			if (icon != null) {
				if (icon.bumpInBeats && Math.floor(beat % icon.stepTempo) == 0) {
					icon.scale.set(0.56 * icon.baseScale, 0.56 * icon.baseScale);
				}
			}
		}
	}

	override public function destroy() {
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		if (musicTimer != null) {
			musicTimer.cancel();
			musicTimer = null;
		}
		if (cachedInstance == this)
			cachedInstance = null;

		songs = null;
		icons = null;
		freeplayData = null;
		charDataCache = null;
		currentAlbumPath = null;

		bg = null;
		buildings = null;
		box = null;
		album = null;
		disk = null;
		artistTxt = null;
		artistSprite = null;
		scoreTxt = null;
		scoreSprite = null;
		diffTxt = null;
		leftArrow = null;
		rightArrow = null;
		camFollow = null;

		super.destroy();
	}
}
