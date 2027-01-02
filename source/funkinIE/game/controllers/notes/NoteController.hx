package funkinIE.game.controllers.notes;

import flixel.util.FlxDestroyUtil;
// song
import core.schema.data.song.SongData;
import core.schema.data.song.SongConfig;
import funkinIE.game.audio.SongAudio;
import funkinIE.game.PlayStateConfig;
// note
import core.schema.data.game.NoteSkinData;
import core.schema.data.game.NoteTypeData;
import funkinIE.game.objects.sprites.notes.*;
import core.assets.NoteSkinLoader;
// rating
import funkinIE.game.controllers.RatingJudge;
import core.schema.data.game.RatingData;
// controllers
import funkinIE.game.controllers.CharacterController;
import funkinIE.game.controllers.InputController;
// flixel idk
import flixel.group.FlxGroup.FlxTypedGroup;
// modding
import modding.scripting.events.CancellableEvent;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class NoteController {
	public var strumlines:Array<Strumline> = [];

	var strumsByChar:Map<String, Strumline> = new Map();

	public var blackBacks:FlxTypedGroup<flixel.FlxSprite> = new FlxTypedGroup<flixel.FlxSprite>();
	public var strums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var notes:FlxTypedGroup<Note> = new FlxTypedGroup<Note>();
	public var sustains:FlxTypedGroup<NoteSustain> = new FlxTypedGroup<NoteSustain>();
	public var splashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();
	public var holdsplashes:FlxTypedGroup<HoldSplash> = new FlxTypedGroup<HoldSplash>();

	public var charStrumOffsets:Map<String, Int> = new Map();

	public var activeOpponentHolds:Map<Int, Bool> = new Map();

	// skin and rating
	public var noteSkin:String = 'default';
	public var noteSkinData:NoteSkinData;
	public var splashesSkinData:NoteSkinData;
	public var holdSkinData:NoteSkinData;
	public var popupsData:Dynamic = null;

	public var judge:RatingJudge;

	public var worstWindow(get, never):Float;

	inline function get_worstWindow()
		return judge.worstWindow;

	public var ratingData(get, never):RatingData;

	inline function get_ratingData()
		return judge.data;

	public inline function getRatingForDiff(d:Float)
		return judge.getRatingForDiff(d);

	public inline function getHealthDrain(n:Note)
		return judge.getHealthDrain(n);

	public inline function getMissScore()
		return judge.getMissScore();

	var noteTypeCache:Map<String, core.schema.data.game.NoteTypeData> = new Map();

	var daSong:SongConfig = new SongConfig();
	var charMap:Map<String, CharDataJson> = new Map();

	var rawNotes:Array<NoteData> = [];
	var rawNoteIndex:Int = 0;

	public var unspawnNotes:Array<Note> = [];

	var noteSpawnIndex:Int = 0;
	var toDestroySet:Map<Note, Bool> = new Map();
	var toDestroyList:Array<Note> = [];

	static inline var GENERATE_AHEAD_MS:Float = 8000.0;

	public var scrollSpeed:Float = 1.0;
	public var targetScrollSpeed:Float = 1.0;

	var scrollTween:flixel.tweens.FlxTween;

	// config
	public var keys:Int = 4;
	public var isDownscroll:Bool = false;
	public var isMiddlescroll:Bool = false;
	public var noteTypeManager:NoteTypeController;
	public var charController:CharacterController = null;
	public var playStateConfig:PlayStateConfig;
	public var songAudio:funkinIE.game.audio.SongAudio;
	public var isGhostTapping:Bool = false;

	var confirmAnims:Array<String> = [];
	var staticAnims:Array<String> = [];

	#if HSCRIPT_ALLOWED
	var scriptNC:ScriptHandler;
	#end

	public var input(get, never):funkinIE.game.controllers.InputController;

	function get_input():funkinIE.game.controllers.InputController {
		for (sl in strumlines)
			if (sl.isPlayer)
				return sl.input;
		return strumlines.length > 0 ? strumlines[strumlines.length - 1].input : new funkinIE.game.controllers.InputController();
	}

	public function dispatchEvent<T:CancellableEvent>(hook:String, event:T):T {
		#if HSCRIPT_ALLOWED
		scriptNC.dispatch(hook, event);
		#end
		return event;
	}

	public function new(daSong:SongConfig, isDownscroll:Bool, isGhostTapping:Bool, script:ScriptHandler, playStateConfig:PlayStateConfig,
			songAudio:funkinIE.game.audio.SongAudio) {
		this.daSong = daSong;
		this.isDownscroll = isDownscroll;
		this.playStateConfig = playStateConfig;
		this.isGhostTapping = isGhostTapping;
		this.songAudio = songAudio;
		#if HSCRIPT_ALLOWED
		scriptNC = script;
		#end

		judge = new RatingJudge(#if HSCRIPT_ALLOWED scriptNC #end);

		loadJson();
		#if HSCRIPT_ALLOWED
		scriptNC.loadFolder('scripts/noteskins/$noteSkin');
		scriptNC.executeAll();
		#end

		var globalOffset = 0;
		for (i in 0...daSong.chars.length) {
			var charData = daSong.chars[i];
			var strumPos = charData.strums?.position;
			var isPlayer = CharacterController.namesPlayer.contains(charData.role);
			var strumsVis = charData?.strums?.visible ?? true;
			var notesVis = charData?.strums?.notesVisible ?? strumsVis;

			var strums = buildStrumline(charData.id, isPlayer);
			strums.strumsVisible = strumsVis;
			strums.notesVisible = notesVis;

			// compat maps
			charStrumOffsets.set(charData.id, globalOffset);
			globalOffset += keys;

			var bg = bglaneBackdrop(strumPos != null ? strumPos[0] : 0);
			strums.blackBack = bg;
			blackBacks.add(bg);

			strums.generateStrums(strumPos != null ? strumPos[0] : 0, strumPos != null ? strumPos[1] : 0, daSong, isDownscroll, SaveData.data.middlescroll);
			bg.visible = strumsVis && notesVis;

			for (s in strums.strums.members)
				if (s != null)
					this.strums.add(s);
		}

		confirmAnims = [for (i in 0...keys) 'confirm$i'];
		staticAnims = [for (i in 0...keys) 'static$i'];
		Console.log("Created Strums");
	}

	function buildStrumline(charId:String, isPlayer:Bool):Strumline {
		var skin = charSkin(charId);
		var strums = new Strumline(charId, isPlayer, keys, skin, skinPart(skin, 'strumnotes'), skinPart(skin, 'splashes'), skinPart(skin, 'holdsplashes'),
			noteSkinData.spacing ?? 0, #if HSCRIPT_ALLOWED scriptNC #end
		);
		strums.input.isGhostTapping = isGhostTapping;
		strums.scrollSpeed = scrollSpeed;
		strums.targetScrollSpeed = targetScrollSpeed;
		strums.isDownscroll = isDownscroll;
		strums.noteController = this;
		strumlines.push(strums);
		strumsByChar.set(charId, strums);
		return strums;
	}

	public function getStrumline(charId:String):Null<Strumline> {
		return strumsByChar.get(charId);
	}

	public function addStrumline(charId:String, isPlayer:Bool, x:Float, y:Float):Strumline {
		var globalOffset = strums.length;
		var strums = buildStrumline(charId, isPlayer);
		charStrumOffsets.set(charId, globalOffset);
		strums.generateStrums(x, y, daSong, isDownscroll, isMiddlescroll);
		for (s in strums.strums.members)
			if (s != null)
				this.strums.add(s);
		return strums;
	}

	public function removeStrumline(charId:String):Bool {
		var strums = strumsByChar.get(charId);
		if (strums == null)
			return false;
		for (s in strums.strums.members)
			this.strums.remove(s, true);
		for (n in strums.notes.members)
			notes.remove(n, true);
		for (s in strums.sustains.members)
			sustains.remove(s, true);
		for (s in strums.splashes.members)
			splashes.remove(s, true);
		for (h in strums.holdsplashes.members)
			holdsplashes.remove(h, true);
		if (strums.blackBack != null)
			blackBacks.remove(strums.blackBack, true);
		strumlines.remove(strums);
		strumsByChar.remove(charId);
		charStrumOffsets.remove(charId);
		strums.destroy();
		return true;
	}

	public function changeCharSkin(charId:String, skin:String):Bool {
		var charData = Lambda.find(daSong.chars, c -> c.id == charId);
		var strums = strumsByChar.get(charId);
		if (charData == null || strums == null || !NoteSkinLoader.exists(skin))
			return false;
		if (charData.strums == null)
			charData.strums = {};

		charData.strums.noteSkin = skin;
		var data:NoteSkinData = skinPart(skin, 'strumnotes');
		strums.applySkin(skin, data);
		strums.doApplyScrollDirection(isDownscroll);
		strums.doApplyMiddlescroll(isMiddlescroll, daSong);
		var reskin = (n:Note) -> {
			if (n == null || n.wasGoodHit || n.strumline != strums)
				return;
			var lane = n.direction;
			n.direction = lane % keys;
			n.noteSkin = skin;
			@:privateAccess n.noteSkinData = data;
			n.loadSprite(data);
			n.direction = lane;
		};
		for (n in strums.notes.members)
			reskin(n);
		for (n in strums.sustains.members)
			reskin(n);
		for (n in unspawnNotes)
			reskin(n);
		if (funkinIE.game.PlayState.instance?.modchartSystem != null)
			funkinIE.game.PlayState.instance.modchartSystem.syncBase();
		return true;
	}

	public inline function skinPart(skin:String, part:String):Null<NoteSkinData>
		return NoteSkinDataConfig.parseNoteSkinData(skin, part, noteSkin);

	public inline function charSkin(charId:String):String
		return NoteSkinDataConfig.parseCharSkin(daSong, charId, noteSkin);

	public inline function popupImage(kind:String, key:String):Dynamic
		return NoteSkinDataConfig.parsePopupImage(popupsData, noteSkin, kind, key);

	public function loadJson():Void {
		noteSkin = NoteSkinDataConfig.resolveName(daSong);
		noteSkinData = skinPart(noteSkin, 'strumnotes');
		splashesSkinData = skinPart(noteSkin, 'splashes');
		holdSkinData = skinPart(noteSkin, 'holdsplashes');
		popupsData = NoteSkinLoader.read(noteSkin, 'popups');

		judge.load(PlayStateConfig.comboSkin);

		keys = noteSkinData?.keys ?? 4;
		scrollSpeed = daSong.speed ?? 1.2;
		targetScrollSpeed = scrollSpeed;
		Console.log("Note Skin JSON loaded");
	}

	public function bglaneBackdrop(x:Float):flixel.FlxSprite {
		final spacing:Float = noteSkinData.spacing ?? 0;
		final width:Float = (keys * 112) + (spacing * (keys - 1)) + 45;
		if (isMiddlescroll)
			x = (FlxG.width / 2) - (width / 2);

		var back = new flixel.FlxSprite(x, 0).makeGraphic(Std.int(width), FlxG.height, flixel.util.FlxColor.BLACK);
		var v:Float = SaveData.data.laneBackdrop;
		back.alpha = (v > 1) ? (v / 100) : v;
		return back;
	}

	public function applyScrollDirection(newDownscroll:Bool):Void {
		if (isDownscroll == newDownscroll)
			return;
		isDownscroll = newDownscroll;
		for (strums in strumlines)
			strums.applyScrollDirection(newDownscroll);
		if (funkinIE.game.PlayState.instance?.controllerHUD != null)
			funkinIE.game.PlayState.instance.controllerHUD.applyDownscroll(newDownscroll);
		for (n in notes.members)
			if (n != null)
				n.noteDownscroll = newDownscroll;
		for (n in sustains.members)
			if (n != null)
				n.noteDownscroll = newDownscroll;
		for (n in unspawnNotes)
			if (n != null) {
				n.noteDownscroll = newDownscroll;
				if ((n is NoteSustain))
					cast(n, NoteSustain).flipY = newDownscroll;
			}
		#if HSCRIPT_ALLOWED
		scriptNC.call("postApplyDownscroll", [newDownscroll]);
		#end
	}

	public function applyMiddlescroll(newMiddlescroll:Bool):Void {
		if (isMiddlescroll == newMiddlescroll)
			return;
		isMiddlescroll = newMiddlescroll;
		for (strums in strumlines)
			strums.applyMiddlescroll(newMiddlescroll, daSong);
		#if HSCRIPT_ALLOWED
		scriptNC.call("postApplyMiddlescroll", [newMiddlescroll]);
		#end
	}

	public function updateLaneBackdropAlpha():Void {
		for (strums in strumlines)
			strums.updateLaneBackdropAlpha();
	}

	public function updateAntialiasingLive(enabled:Bool):Void {
		for (strums in strumlines)
			strums.updateAntialiasing(enabled);
	}

	public function tweenScrollSpeed(target:Float, duration:Float, ?ease:flixel.tweens.FlxEase.EaseFunction):Void {
		scrollTween?.cancel();
		if (duration <= 0 || ease == null) {
			scrollSpeed = targetScrollSpeed = target;
			syncScrollToAll(target);
			return;
		}
		scrollTween = flixel.tweens.FlxTween.num(scrollSpeed, target, duration, {ease: ease}, v -> {
			scrollSpeed = targetScrollSpeed = v;
			syncScrollToAll(v);
		});
	}

	inline function syncScrollToAll(v:Float):Void {
		for (strums in strumlines) {
			strums.scrollSpeed = v;
			strums.targetScrollSpeed = v;
		}
	}

	public function generateNotes(songTime:Float, daSong:SongConfig):Void {
		if (daSong.songData == null) {
			Console.log('songData null, generated 0 notes', true);
			return;
		}
		#if HSCRIPT_ALLOWED
		scriptNC.call("onGenerateNotes", []);
		#end

		noteSpawnIndex = 0;
		rawNoteIndex = 0;
		unspawnNotes = [];
		noteTypeManager = new NoteTypeController();
		noteTypeManager.initNoteType(daSong.songData.notes);

		charMap = new Map();
		for (c in daSong.chars)
			charMap.set(c.id, c);

		rawNotes = daSong.songData.notes.copy();
		rawNotes.sort((a, b) -> Std.int(a.time - b.time));

		if (songTime > 0)
			while (rawNoteIndex < rawNotes.length && rawNotes[rawNoteIndex].time < songTime - 1000)
				rawNoteIndex++;

		#if HSCRIPT_ALLOWED
		scriptNC.call("postGenerateNotes", []);
		#end
	}

	function buildNoteFromRaw(data:NoteData):Void {
		var charData = charMap.get(data.char);
		if (charData == null)
			return;
		var strums = strumsByChar.get(charData.id);
		if (strums == null)
			return;
		var strum = strums.strums.members[data.lane];
		if (strum == null)
			return;

		var skinForChar = charSkin(charData.id);
		var charSkinData:NoteSkinData = skinPart(skinForChar, 'strumnotes');
		var noteTypeSkin = getNoteTypeData(data.type);
		var effectiveSkin = (noteTypeSkin?.visual?.noteSkin != null) ? noteTypeSkin.visual.noteSkin : charSkinData;
		var globalLane = (charStrumOffsets.get(charData.id) ?? 0) + data.lane;
		var scrollM = 0.45 * strums.scrollSpeed;

		var mustPress = CharacterController.namesPlayer.contains(charData.role);
		var note = makeNote(strums, strum, data, effectiveSkin, skinForChar);
		initLane(note, data, strum, strums, globalLane, scrollM, mustPress);

		#if HSCRIPT_ALLOWED
		scriptNC.call("onGenerateNote", [note]);
		noteTypeManager.onNoteGenerate(note);
		#end

		if (data.length > 0) {
			var sustain = makeSustain(strums, strum, data, data.time, data.length, false, charSkinData, skinForChar);
			initLane(sustain, data, strum, strums, globalLane, scrollM, mustPress);
			#if HSCRIPT_ALLOWED
			scriptNC.call("onGenerateSustain", [sustain]);
			#end
			unspawnNotes.push(sustain);

			var end = makeSustain(strums, strum, data, data.time + data.length, 0, true, charSkinData, skinForChar);
			initLane(end, data, strum, strums, globalLane, scrollM, mustPress);
			end.parentNote = sustain;
			#if HSCRIPT_ALLOWED
			scriptNC.call("onGenerateEndSustain", [end]);
			#end
			unspawnNotes.push(end);
		}
		unspawnNotes.push(note);
	}

	function initLane(note:Note, data:NoteData, strum:StrumNote, strums:Strumline, globalLane:Int, scrollM:Float, mustPress:Bool):Void {
		note.ID = globalLane;
		note.direction = globalLane;
		note.localLane = data.lane;
		note.strumTime = data.time;
		note.mustPress = mustPress;
		note.noteControl = this;
		note.strum = strum;
		note.strumline = strums;
		note.alpha = strums.alpha;
		note.visible = strums.notesVisible;
		note.noteType = data.type ?? 'normal';
		note.scrollMult = scrollM;
		note.noteDownscroll = strums.isDownscroll;
	}

	function makeNote(strums:Strumline, strum:StrumNote, data:NoteData, skinData:NoteSkinData, skinName:String):Note {
		var note:Note;
		if (strums.notePool.length > 0) {
			note = strums.notePool.pop();
			note.revive();
			note.reinit(data.time, keys, strum.x, 0, skinData, skinName, data.lane);
		} else
			note = new Note(data.time, keys, strum.x, 0, skinData, skinName, data.lane, data.type);
		return note;
	}

	function makeSustain(strums:Strumline, strum:StrumNote, data:NoteData, time:Float, length:Float, isEnd:Bool, skinData:NoteSkinData,
			skinName:String):NoteSustain {
		var sustain:NoteSustain = null;
		var i = strums.sustainPool.length;
		while (--i >= 0)
			if ((strums.sustainPool[i] is NoteSustainTrail) != isEnd) {
				sustain = strums.sustainPool.splice(i, 1)[0];
				break;
			}

		if (sustain != null) {
			sustain.revive();
			sustain.reinitSustain(time, keys, strum.x, 0, skinData, skinName, data.lane, length, data.type, isEnd);
		} else if (isEnd)
			sustain = new NoteSustain(time, keys, strum.x, 0, skinData, skinName, data.lane, length, data.type, isEnd);
		else
			sustain = new NoteSustainTrail(time, keys, strum.x, 0, skinData, skinName, data.lane, length, data.type, isEnd);
		sustain.flipY = strums.isDownscroll;
		sustain.origin.y = 0;
		return sustain;
	}

	public function update(songTime:Float):Void {
		var elapsed = FlxG.elapsed;
		for (strums in strumlines)
			strums.update(elapsed);
		for (strums in strumlines)
			if (strums.isPlayer) {
				strums.input.beginFrame();
				scrollSpeed = strums.scrollSpeed;
				break;
			}
		updateNotes(songTime);
	}

	public function updateNotes(songTime:Float):Void {
		#if HSCRIPT_ALLOWED
		scriptNC.call("onNoteUpdate", [songTime]);
		#end

		while (rawNoteIndex < rawNotes.length) {
			var data = rawNotes[rawNoteIndex];
			if (data.time - songTime > GENERATE_AHEAD_MS)
				break;
			buildNoteFromRaw(data);
			rawNoteIndex++;
			rawNotes[rawNoteIndex - 1] = null;
		}

		var spawnWindow:Float = Math.max(2000, (FlxG.height + 200) / (0.45 * Math.max(0.1, Math.min(scrollSpeed, targetScrollSpeed))));
		while (noteSpawnIndex < unspawnNotes.length) {
			var note = unspawnNotes[noteSpawnIndex];
			var sustain = Std.downcast(note, NoteSustain);
			var spawnTime = note.strumTime;
			if (sustain != null && sustain.isSustainEnd && sustain.parentNote != null)
				spawnTime = sustain.parentNote.strumTime;

			if (spawnTime - songTime < spawnWindow) {
				var strums = note.strumline;
				note.visible = note.strum.visible && (strums != null ? strums.notesVisible : true);
				if (strums != null)
					note.alpha = strums.alpha;
				if (sustain != null) {
					sustains.add(sustain);
					strums?.sustains.add(sustain);
				} else {
					notes.add(note);
					strums?.notes.add(note);
				}
				noteSpawnIndex++;
			} else
				break;
		}

		toDestroySet.clear();
		activeOpponentHolds.clear();
		toDestroyList.resize(0);

		// notes
		for (note in notes.members) {
			if (note == null)
				continue;
			note.updatePosition(songTime);

			#if HSCRIPT_ALLOWED
			if (scriptNC.hasScripts)
				scriptNC.call("onNoteMovement", [note, songTime]);
			#end

			if (note.tooLate)
				markMissed(note);
			if (!note.mustPress && note.wasGoodHit && !note.alive)
				queueDestroy(note);

			if (note.isOffscreen()) {
				if (note.mustPress)
					markMissed(note);
				queueDestroy(note);
			}
		}

		// sustain body
		for (sustain in sustains.members) {
			if (sustain == null)
				continue;
			var lk = sustain.localLane;

			// CPU hold splashes
			if (!sustain.isSustainEnd) {
				if (!isMiddlescroll && !sustain.mustPress)
					updateHold(sustain, songTime, confirmAnims[lk], staticAnims[lk], false);
				else if (sustain.mustPress && playStateConfig.botplayOn)
					updateHold(sustain, songTime, confirmAnims[lk], staticAnims[lk], true);
			}
			else // sustain end
			{
				#if HSCRIPT_ALLOWED
				if (scriptNC.callCancellable('onEndSustainMovementCancel', []))
					continue;
				#end
				var body = sustain.parentNote;
				if (body == null) {
					queueDestroy(sustain);
					continue;
				}
				if (!body.alive)
					continue;
				if (toDestroySet.exists(body)) {
					queueDestroy(sustain);
					continue;
				}
				sustain.updateEnd(body);
				#if HSCRIPT_ALLOWED
				if (scriptNC.hasScripts)
					scriptNC.call("onEndSustainMovement", [songTime]);
				#end
				continue;
			}

			// sustain body
			#if HSCRIPT_ALLOWED
			if (scriptNC.hasScripts && scriptNC.callCancellable('onSustainMovementCancel', []))
				continue;
			#end

			sustain.updateBody(songTime);

			#if HSCRIPT_ALLOWED
			if (scriptNC.hasScripts)
				scriptNC.call("onSustainMovement", [sustain, songTime]);
			#end

			if (sustain.hasEnded(songTime)) {
				if (sustain.isHeld) {
					sustain.isHeld = false;
					stopHoldSplash(sustain.strum);
				}
				queueDestroy(sustain);
			} else if (sustain.isOffscreen())
				queueDestroy(sustain);
		}

		for (strums in strumlines) {
			for (hs in strums.holdsplashes.members) {
				if (hs == null || !hs.alive)
					continue;
				var strum = strums.holdSplashToStrum.get(hs);
				if (strum != null && (hs.x != strum.x || hs.y != strum.y))
					hs.setPosition(strum.x, strum.y);
			}
		}

		for (note in toDestroyList)
			if (note != null)
				destroyNotes(note);

		#if HSCRIPT_ALLOWED
		scriptNC.call("postNoteUpdate", [songTime]);
		#end
	}

	function updateHold(sustain:NoteSustain, songTime:Float, confirm:String, stat:String, botHit:Bool):Void {
		var lk = sustain.localLane;
		var strums = sustain.strumline;
		var inHold = songTime >= sustain.strumTime && songTime <= sustain.strumTime + sustain.length;
		if (inHold) {
			if (botHit)
				sustain.wasNoteHit = true;
			if (!sustain.isHeld) {
				sustain.isHeld = true;
				spawnHoldSplash(sustain.strum, lk, sustain.noteType);
				syncHoldSplashToGlobal(strums);
			}
			sustain.strum.playAnim(confirm, false);
			if (strums != null) {
				strums.activeOpponentHolds.set(lk, true);
				activeOpponentHolds.set(sustain.direction, true);
			}
		} else if (sustain.isHeld) {
			sustain.isHeld = false;
			stopHoldSplash(sustain.strum);
			sustain.strum.playAnim(stat, true);
			if (strums != null) {
				strums.activeOpponentHolds.remove(lk);
				activeOpponentHolds.remove(sustain.direction);
			}
		}
	}

	var globalHoldSet:Map<HoldSplash, Bool> = new Map();

	inline function syncHoldSplashToGlobal(strums:Strumline):Void {
		if (strums == null)
			return;
		for (h in strums.holdsplashes.members)
			if (h != null && !globalHoldSet.exists(h)) {
				holdsplashes.add(h);
				globalHoldSet.set(h, true);
			}
	}

	public function spawnSplash(strum:StrumNote, direction:Int, noteType:String = 'normal'):Void {
		for (strums in strumlines) {
			if (strums.strums.members.indexOf(strum) >= 0) {
				strums.spawnSplash(strum, direction, noteType);
				for (s in strums.splashes.members)
					if (s != null && !splashes.members.contains(s))
						splashes.add(s);
				return;
			}
		}
	}

	public function spawnHoldSplash(strum:StrumNote, direction:Int, noteType:String = 'normal'):Void {
		for (strums in strumlines) {
			if (strums.strums.members.indexOf(strum) >= 0) {
				strums.spawnHoldSplash(strum, direction, noteType);
				syncHoldSplashToGlobal(strums);
				return;
			}
		}
	}

	public function stopHoldSplash(strum:StrumNote):Void {
		for (strums in strumlines)
			if (strums.strums.members.indexOf(strum) >= 0) {
				strums.stopHoldSplash(strum);
				return;
			}
	}

	public function destroyNotes(note:Note):Void {
		#if HSCRIPT_ALLOWED
		if (scriptNC.callCancellable('onDestroyNotesCancel', []))
			return;
		#end
		note.strumline?.destroyNote(note);
		if ((note is NoteSustain))
			sustains.remove(cast note, true);
		else
			notes.remove(note, true);
		#if HSCRIPT_ALLOWED
		scriptNC.call("onDestroyNotes", [note]);
		#end
	}

	public function getHittableNote(charId:String, dir:Int, mustPress:Bool = true):Note {
		#if HSCRIPT_ALLOWED
		if (scriptNC.callCancellable('onHittableNoteCancel', []))
			return null;
		#end
		var strums = strumsByChar.get(charId);
		return strums?.getHittableNote(dir, mustPress);
	}

	public function getCharStrums(charId:String):Array<StrumNote> {
		#if HSCRIPT_ALLOWED
		if (scriptNC.callCancellable('onGetCharStrumsCancel', []))
			return [];
		#end
		var strums = strumsByChar.get(charId);
		if (strums == null)
			return [];
		#if HSCRIPT_ALLOWED
		scriptNC.call("onGetCharStrums", []);
		#end
		var result = [for (s in strums.strums.members) if (s != null) s];
		#if HSCRIPT_ALLOWED
		scriptNC.call("postGetCharStrums", []);
		#end
		return result;
	}

	function getNoteTypeData(noteType:String):Null<NoteTypeData> {
		if (noteType == null || noteType == 'normal' || noteType == '')
			return null;
		if (noteTypeCache.exists(noteType))
			return noteTypeCache.get(noteType);

		var path = Paths.json('game/notetypes/$noteType');

		var data:NoteTypeData = path != null ? FormatJson.readJson(path) : null;
		noteTypeCache.set(noteType, data);
		return data;
	}

	inline function queueDestroy(n:Note):Void {
		if (toDestroySet.exists(n))
			return;
		toDestroySet.set(n, true);
		toDestroyList.push(n);
	}

	inline function markMissed(note:Note):Void {
		if (note.wasMissed || note.wasGoodHit)
			return;
		note.wasMissed = true;
		note.alpha = 0.4;
		final event = note.strumline?.input.applyMiss(playStateConfig, this, songAudio, note);
		note.playMissAnim = event?.playAnim ?? true;
		if (note.playMissAnim)
			charController?.playMissAnim(note.direction);
	}

	public function destroy():Void {
		rawNotes = null;
		charMap = null;

		NoteSkinDataConfig.clearCache();

		noteTypeCache = null;
		judge = null;

		for (strums in strumlines)
			strums.destroy();
		strumlines = null;
		strumsByChar = null;
		charStrumOffsets = null;
		activeOpponentHolds = null;
		strums.destroy();
		strums = null;

		notes = FlxDestroyUtil.destroy(notes);
		sustains = FlxDestroyUtil.destroy(sustains);

		splashes.destroy();
		splashes = null;
		holdsplashes.destroy();
		holdsplashes = null;
		blackBacks.destroy();
		blackBacks = null;
		scrollTween?.cancel();
	}
}
