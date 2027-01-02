package funkinIE.game.controllers;

import funkinIE.game.PlayState;
import funkinIE.game.PlayStateConfig;
import funkinIE.game.objects.sprites.Character;
import core.graphics.sprites.FunkinSpriteRegistry;
import funkinIE.game.controllers.notes.NoteController;
import flixel.group.FlxGroup.FlxTypedGroup;
import funkinIE.game.audio.SongAudio;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class CharacterController extends FunkinSpriteRegistry {
	public var isPlayer:Bool = true;

	public var chars:Character;

	// compat vars
	public var boyfriend(get, set):Character;

	function get_boyfriend():Character
		return playerChars.length > 0 ? playerChars[0] : null;

	function set_boyfriend(v:Character):Character {
		if (playerChars.length > 0)
			playerChars[0] = v;
		else
			playerChars.push(v);
		return v;
	}

	public var dad(get, set):Character;

	function get_dad():Character
		return opponentChars.length > 0 ? opponentChars[0] : null;

	function set_dad(v:Character):Character {
		if (opponentChars.length > 0)
			opponentChars[0] = v;
		else
			opponentChars.push(v);
		return v;
	}

	public var gf(get, set):Character;

	function get_gf():Character
		return gfChars.length > 0 ? gfChars[0] : null;

	function set_gf(v:Character):Character {
		if (gfChars.length > 0)
			gfChars[0] = v;
		else
			gfChars.push(v);
		return v;
	}

	public var rating:funkinIE.game.objects.sprites.hud.PopUp;

	public static var namesPlayer:Array<String> = ['bf', 'boyfriend', 'player'];
	public static var namesGf:Array<String> = ['gf', 'girlfriend', 'mid', 'idk'];
	public static var namesOpponent:Array<String> = ['opponent', 'dad', 'bot', 'cpu'];

	var playerChars:Array<Character> = [];
	var opponentChars:Array<Character> = [];
	var gfChars:Array<Character> = [];

	// the strumline's input is the one that gets the ghost tapping option -JloorDev
	var input(get, never):InputController;

	function get_input():InputController
		return noteController.input;

	var isGhostTapping:Bool = true;

	var noteController:NoteController;
	var songAudio:SongAudio;
	var playStateConfig:PlayStateConfig;

	#if HSCRIPT_ALLOWED
	var scriptMap:Map<String, ScriptHandler> = [];
	#end

	public function new(?id:String, ?x:Float = 0, ?y:Float = 0) {
		super(id, x, y);
	}

	public function initControllers(nc:NoteController, audio:SongAudio, cfg:PlayStateConfig):Void {
		noteController = nc;
		songAudio = audio;
		playStateConfig = cfg;
		isGhostTapping = SaveData.data.ghosttaping;
		#if HSCRIPT_ALLOWED
		noteController.input.onNoteHit = function(note) {
			@:privateAccess {
				if (PlayState.instance?.script != null)
					PlayState.instance.script.call('onNoteHit', [note]);
			}
		};
		noteController.input.onMiss = function() {
			@:privateAccess {
				if (PlayState.instance?.script != null)
					PlayState.instance.script.call('onNoteMiss', []);
			}
		};
		#end
	}

	public function syncGhostTapping():Void {
		isGhostTapping = SaveData.data.ghosttaping;
		if (noteController != null) {
			noteController.isGhostTapping = isGhostTapping;
			for (sl in noteController.strumlines)
				sl.input.isGhostTapping = isGhostTapping;
		}
	}

	// first the chart ID, then the character's name or the IDs from their JSON
	override public function get(id:String):Null<core.graphics.sprites.FunkinSprite> {
		var exact = super.get(id);
		if (exact != null || id == null)
			return exact;

		for (list in [opponentChars, playerChars, gfChars])
			for (char in list)
				if (char.curCharacter == id || char.characterData?.meta?.ids?.contains(id) == true)
					return char;

		return null;
	}

	public function loadCharacter(id:String, name:String, role:String, targetGroup:FlxTypedGroup<flixel.FlxBasic>, script:ScriptHandler):Character {
		if (hasId(id))
			return cast(get(id), Character);

		chars = new Character(id, name);
		chars.isPlayer = namesPlayer.contains(role);
		chars.applyPlayerFlip();

		#if HSCRIPT_ALLOWED
		scriptMap.set(id, script);
		#end

		registry.set(id, chars);
		chars.indexGroup = targetGroup;
		for (layer in chars.layers)
			targetGroup.add(layer);
		targetGroup.add(chars);

		var namesIdk = namesPlayer.contains(role) ? playerChars : namesOpponent.contains(role) ? opponentChars : namesGf.contains(role) ? gfChars : null;
		if (namesIdk != null)
			namesIdk.push(chars);

		return chars;
	}

	public function processInput(noteController:NoteController, songAudio:SongAudio, playStateConfig:PlayStateConfig):Void {
		for (char in playerChars) {
			var sl = noteController.getStrumline(char.id);
			if (sl == null)
				continue;
			var strumsArr = sl.strums.members;
			#if HSCRIPT_ALLOWED
			var charScript = scriptMap.get(char.id);
			#end

			for (i in 0...strumsArr.length) {
				if (strumsArr[i] == null)
					continue;
				if (playStateConfig.botplayOn) {
					processBotplayLane(char, strumsArr, i, noteController, playStateConfig);
				} else {
					processPlayerLane(char, strumsArr, i, noteController, songAudio, playStateConfig);
				}
			}
		}

		// opponent / cpu
		for (char in opponentChars) {
			var sl = noteController.getStrumline(char.id);
			if (sl == null)
				continue;
			var strumsArr = sl.strums.members;
			#if HSCRIPT_ALLOWED
			var charScript = scriptMap.get(char.id);
			#end

			for (i in 0...strumsArr.length) {
				if (strumsArr[i] == null)
					continue;
				var note = noteController.getHittableNote(char.id, i, false);
				if (note != null) {
					input.isCPUHit(strumsArr, noteController, char.id, i, false);
					#if V_SLICE_SUPPORT
					modding.vslice.VSliceHooks.dispatch('onNoteHit', modding.vslice.VSliceHooks.noteEvent('NOTE_HIT', note, 'sick'));
					#end
					#if HSCRIPT_ALLOWED
					charScript?.call("onOpponentHit", [note]);
					#end
				} else {
					#if HSCRIPT_ALLOWED
					charScript?.call("onNoteSustainCPU", []);
					#end
					var holdingActive = sl.activeOpponentHolds.exists(i);
					if (holdingActive) {
						strumsArr[i].playAnim('confirm' + i, false);
						strumsArr[i].confirmHoldTimer = -1;
					} else if (strumsArr[i].confirmHoldTimer < 0)
						strumsArr[i].playAnim('static' + i, true);
					#if HSCRIPT_ALLOWED
					charScript?.call("postNoteSustainCPU", []);
					#end
				}
			}
		}
	}

	function processPlayerLane(char:Character, strums:Array<funkinIE.game.objects.sprites.notes.StrumNote>, i:Int, nc:NoteController, audio:SongAudio,
			cfg:PlayStateConfig):Void {
		if (cfg.inputLocked)
			return;

		#if HSCRIPT_ALLOWED
		var charScript = scriptMap.get(char.id);
		#end

		switch input.processLane(i, strums[i], nc, audio, cfg) {
			case NoteHit(note):
				if (note.playHitAnim) {
					setSing(char, note.direction);
					char.isMiss = false;
				}
				#if V_SLICE_SUPPORT
				modding.vslice.VSliceHooks.dispatch('onNoteHit', modding.vslice.VSliceHooks.noteEvent('NOTE_HIT', note, note.rating));
				#end
				if (rating != null && note.countHit)
					rating.onPlayerHit();
				#if HSCRIPT_ALLOWED
				charScript?.call("onPlayerHit", [note]);
				#end

			case GhostTap:
				if (!input.isGhostTapping) {
					#if V_SLICE_SUPPORT
					modding.vslice.VSliceHooks.dispatch('onNoteGhostMiss',
						modding.vslice.VSliceHooks.event('NOTE_GHOST_MISS', {dir: i, hasMissed: true, playAnim: true}));
					#end
					char.playAnim(Character.getCharAnim(i) + 'miss', true);
					char.isSing = false;
					char.isMiss = true;
					char.singCountTime = 0;
				}

			case SustainHeld(sustain):
				holdSing(char, sustain.direction);

			case SustainDropped | Nothing:
				getCharMiss(char, nc, strums, i);
		}

		#if HSCRIPT_ALLOWED
		charScript?.call("postPlayerHit", []);
		#end
	}

	function processBotplayLane(char:Character, strums:Array<funkinIE.game.objects.sprites.notes.StrumNote>, i:Int, nc:NoteController,
			cfg:PlayStateConfig):Void {
		var note = nc.getHittableNote(char.id, i, true);
		if (note != null) {
			var diff = note.strumTime - RhythmCore.songPosition;
			if (diff <= 0) {
				strums[i].startConfirm();
				note.wasGoodHit = true;
				var ratingType = nc.getRatingForDiff(diff);
				if (ratingType != null) {
					PlayStateConfig.score += nc.judge.getScoreForDiff(diff, ratingType);
					cfg.health += ratingType.health;
					PlayStateConfig.combo = nc.judge.isComboBreak(ratingType) ? 0 : PlayStateConfig.combo + 1;
					note.rating = ratingType.name;
					cfg.rating = ratingType.name;
				}
				for (sustain in nc.sustains.members) {
					if (sustain == null || !sustain.alive)
						continue;
					if (sustain.strum == strums[i] && sustain.strumTime == note.strumTime)
						sustain.wasNoteHit = true;
				}
				note.kill();
				strums[i].confirmHoldTimer = 0;
				if (ratingType != null && ratingType.splash)
					nc.spawnSplash(strums[i], i, note.noteType);
				setSing(char, note.direction);
				char.isMiss = false;
				#if HSCRIPT_ALLOWED
				scriptMap.get(char.id)?.call("onPlayerHit", [note]);
				#end
				#if V_SLICE_SUPPORT
				modding.vslice.VSliceHooks.dispatch('onNoteHit', modding.vslice.VSliceHooks.noteEvent('NOTE_HIT', note, note.rating));
				#end
			}
		}
		var holdingActive = nc.getStrumline(char.id)?.activeOpponentHolds.exists(i);
		if (holdingActive)
			strums[i].playAnim('confirm' + i, false);
		else if (strums[i].confirmHoldTimer < 0)
			strums[i].playAnim('static' + i, true);
	}

	public function getCharMiss(char:Character, noteController:NoteController, strums, i:Int):Void {
		for (note in noteController.notes.members) {
			if (note == null || !note.alive || !note.wasMissed || note.wasGoodHit || !note.playMissAnim || note.strum != strums[i])
				continue;
			if (rating != null)
				rating.onNoteHitMiss();
			#if V_SLICE_SUPPORT
			modding.vslice.VSliceHooks.dispatch('onNoteMiss', modding.vslice.VSliceHooks.noteEvent('NOTE_MISS', note));
			#end
			char.playAnim(Character.getCharAnim(note.direction) + 'miss', true);
			char.isSing = false;
			char.isMiss = true;
			char.singCountTime = 0;
			cryGf();
			#if HSCRIPT_ALLOWED
			scriptMap.get(char.id)?.call("onNoteHitMiss", [note]);
			#end
		}
	}

	public function playMissAnim(dir:Int):Void {
		for (char in playerChars) {
			var offset = noteController?.charStrumOffsets.get(char.id) ?? 0;
			var localDir = dir - offset;
			if (localDir < 0 || localDir >= 4)
				continue;
			if (rating != null)
				rating.onNoteHitMiss();
			char.playAnim(Character.getCharAnim(dir) + 'miss', true);
			char.isSing = false;
			char.isMiss = true;
			char.singCountTime = 0;
			#if HSCRIPT_ALLOWED
			scriptMap.get(char.id)?.call("onNoteHitMiss", []);
			#end
		}
	}

	public function isSinging(noteController:NoteController):Void {
		for (char in opponentChars) {
			var sl = noteController.getStrumline(char.id);
			if (sl == null)
				continue;
			var strumsArr = sl.strums.members;
			var globalLane = noteController.charStrumOffsets.get(char.id);
			for (i in 0...strumsArr.length) {
				if (strumsArr[i] == null)
					continue;
				var note = noteController.getHittableNote(char.id, i, false);
				if (note != null) {
					setSing(char, note.direction);
					continue;
				}
				var holdingActive = sl.activeOpponentHolds.exists(i);
				if (holdingActive)
					holdSing(char, (globalLane ?? 0) + i);
				else if (strumsArr[i].confirmHoldTimer < 0)
					strumsArr[i].playAnim('static' + i, true);
			}
		}
	}

	public function danceAll():Void {
		for (chars in [playerChars, opponentChars, gfChars])
			for (char in chars)
				char.dance();
	}

	public function removeChar(id:String):Void {
		if (!hasId(id))
			return;
		chars = cast(get(id), Character);
		for (layer in chars.layers) {
			PlayState.instance.remove(layer);
			layer.destroy();
		}
		PlayState.instance.remove(chars);
		chars.destroy();
		registry.remove(id);
		playerChars.remove(chars);
		opponentChars.remove(chars);
		gfChars.remove(chars);
		#if HSCRIPT_ALLOWED
		scriptMap.remove(id);
		#end
	}

	public function cryGf():Void {
		for (gf in gfChars)
			if (gf.existsAnim('sad'))
				gf.playAnim('sad', true);
	}

	public function resetAll():Void {
		for (chars in [playerChars, opponentChars, gfChars])
			for (char in chars) {
				char.isSing = false;
				char.isMiss = false;
				char.singCountTime = 0;
			}
		danceAll();
	}

	public function isPlayerMissing():Bool
		return Lambda.exists(playerChars, c -> c.isMiss);

	public function getActiveSingingChar():Null<Character>
		return Lambda.find(playerChars, c -> c.isSing) ?? Lambda.find(opponentChars, c -> c.isSing);

	function holdSing(char:Character, dir:Int):Void {
		var cur = char.layers.length > 0 ? char.layers[0].currentAnim : null;
		if (char.isSing && cur != null && cur.startsWith(Character.getCharAnim(dir))) {
			char.singCountTime = 0;
			return;
		}
		setSing(char, dir);
	}

	inline function setSing(char:Character, dir:Int):Void {
		#if HSCRIPT_ALLOWED
		var charScript = scriptMap.get(char.id);
		charScript?.call("onSing", [dir]);
		#end
		char.playAnim(Character.getCharAnim(dir), true);
		char.singCountTime = 0;
		char.isSing = true;
		#if HSCRIPT_ALLOWED
		charScript?.call("postSing", []);
		#end
	}

	override public function destroy():Void {
		playerChars = null;
		opponentChars = null;
		noteController = null;
		songAudio = null;
		playStateConfig = null;
		gfChars = null;
		#if HSCRIPT_ALLOWED
		scriptMap = null;
		#end
		super.destroy();
	}
}
