package funkinIE.game.controllers;

import funkinIE.game.PlayState;
import core.schema.enums.InputType;
import funkinIE.game.audio.SongAudio;
import funkinIE.game.controllers.notes.NoteController;
import funkinIE.game.objects.sprites.notes.Note;
import funkinIE.game.objects.sprites.notes.StrumNote;
import funkinIE.game.objects.sprites.notes.NoteSustain;
import modding.scripting.events.PlayerHitEvent;
import modding.scripting.events.PlayerMissEvent;

private typedef InputEvent = {
	lane:Int,
	songTime:Float
}

class InputController {
	public var isGhostTapping:Bool = true;
	public var control:Controls;

	public var onNoteHit:Note->Void = function(_) {};
	public var onMiss:Void->Void = function() {};
	public var onSustainDrop:Void->Void = function() {};

	var pressBuffer:Array<InputEvent> = [];
	var releaseBuffer:Array<InputEvent> = [];

	var frameStartMs:Float = 0;
	var frameStartSongPos:Float = 0;

	public function new() {
		control = core.ConfigMain.controls;
	}

	public function beginFrame():Void {
		frameStartMs = lime.system.System.getTimer();
		frameStartSongPos = RhythmCore.songPosition;
	}

	inline function songPosAt(eventMs:Float):Float {
		var delta = frameStartMs - eventMs;
		if (delta < 0 || delta > 200)
			return frameStartSongPos;
		return frameStartSongPos - delta;
	}

	// player
	public function processLane(i:Int, strum:StrumNote, noteController:NoteController, songAudio:SongAudio, playStateConfig:PlayStateConfig):InputType {
		if (control.justPressed("noteKeys", i)) {
			pressBuffer.push({lane: i, songTime: songPosAt(lime.system.System.getTimer())});
			return onPressed(i, strum, noteController, songAudio, playStateConfig, pressBuffer[pressBuffer.length - 1].songTime);
		}

		if (control.getGroupInput("noteKeys")[i])
			return onHeld(i, strum, noteController);

		if (control.justReleased("noteKeys", i)) {
			releaseBuffer.push({lane: i, songTime: songPosAt(lime.system.System.getTimer())});
			return onReleased(i, strum, noteController, songAudio, playStateConfig, releaseBuffer[releaseBuffer.length - 1].songTime);
		}

		return Nothing;
	}

	public function applyMiss(playStateConfig:PlayStateConfig, noteController:NoteController, songAudio:SongAudio, ?missedNote:Note):PlayerMissEvent {
		final event = noteController.dispatchEvent('onPlayerMiss',
			new PlayerMissEvent(missedNote, noteController.getMissScore(), noteController.getHealthDrain(missedNote)));
		if (event.cancelled)
			return event;

		onMiss();
		songAudio.onMiss();
		noteController.noteTypeManager?.onNoteMiss(missedNote);
		playStateConfig.health += event.health;
		PlayStateConfig.score += event.score;
		PlayStateConfig.misses++;
		PlayStateConfig.combo = 0;
		PlayStateConfig.totalNotes++;
		return event;
	}

	function onPressed(i:Int, strum:StrumNote, nc:NoteController, audio:SongAudio, cfg:PlayStateConfig, songPos:Float):InputType {
		var note = findBestNote(strum, nc, songPos);
		if (note != null) {
			registerHit(i, note, strum, nc, cfg, songPos);
			onNoteHit(note);
			nc.noteTypeManager?.onNoteHit(note);
			return NoteHit(note);
		}
		strum.playAnim('press$i', true);
		if (!isGhostTapping)
			applyMiss(cfg, nc, audio);

		var missTarget:Note = null;
		var bestDiff = Math.POSITIVE_INFINITY;
		for (n in nc.notes.members) {
			if (n == null || !n.alive || !n.mustPress || n.strum != strum || n.wasGoodHit || n.wasMissed)
				continue;
			if (songPos < n.strumTime - nc.worstWindow)
				continue;
			var d = Math.abs(n.strumTime - songPos);
			if (d < bestDiff) {
				bestDiff = d;
				missTarget = n;
			}
		}
		if (missTarget != null)
			missTarget.wasMissed = true;

		return GhostTap;
	}

	function onHeld(i:Int, strum:StrumNote, nc:NoteController):InputType {
		var songPos = RhythmCore.songPosition;
		var heldSustain:NoteSustain = null;
		for (sustain in nc.sustains.members) {
			if (!isSustainOnStrum(sustain, strum))
				continue;
			var canHold = sustain.wasNoteHit
				&& !sustain.wasMissed
				&& songPos >= sustain.strumTime - 50
				&& songPos <= sustain.strumTime + sustain.length;
			if (canHold) {
				if (!sustain.isHeld)
					nc.spawnHoldSplash(strum, i, sustain.noteType);
				sustain.isHeld = true;
				strum.playAnim('confirm$i', false);
				heldSustain = sustain;
			} else if (sustain.isHeld) {
				// sustain finished
				sustain.isHeld = false;
				nc.stopHoldSplash(strum);
				strum.playAnim('press$i', true);
			}
		}

		if (heldSustain == null) {
			var anim = strum.currentAnim ?? '';
			if (anim.startsWith('confirm')) {
				var curAnim = strum.animation?.curAnim;
				if (curAnim == null || curAnim.finished)
					strum.playAnim('press$i', true);
			}
		}

		return heldSustain != null ? SustainHeld(heldSustain) : Nothing;
	}

	function onReleased(i:Int, strum:StrumNote, nc:NoteController, audio:SongAudio, cfg:PlayStateConfig, songPos:Float):InputType {
		var dropped = false;
		for (sustain in nc.sustains.members) {
			if (!isSustainOnStrum(sustain, strum) || !sustain.isHeld)
				continue;
			sustain.isHeld = false;
			nc.stopHoldSplash(strum);
			var remaining = (sustain.strumTime + sustain.length) - songPos;
			if (remaining > 50) {
				sustain.wasMissed = true;
				sustain.canBeHit = false;
				onSustainDrop();
				applyMiss(cfg, nc, audio);
				dropped = true;
			}
		}
		strum.playAnim('static$i', true);
		final hud = PlayState.instance?.controllerHUD.scoreText;
		if (hud != null)
			hud.lerpScore = false;
		return dropped ? SustainDropped : Nothing;
	}

	// Find the note closest to the current `strumTime` within the hit range.
	function findBestNote(strum:StrumNote, nc:NoteController, songPos:Float):Null<Note> {
		var best:Note = null;
		var bestDiff = Math.POSITIVE_INFINITY;
		for (note in nc.notes.members) {
			if (note == null || !note.alive || !note.mustPress || note.wasGoodHit || note.wasMissed)
				continue;
			if (note.strum != strum)
				continue;
			var diff = Math.abs(note.strumTime - songPos);
			if (diff <= nc.worstWindow && diff < bestDiff) {
				bestDiff = diff;
				best = note;
			}
		}
		return best;
	}

	var scoreBeforeHit:Float = 0;

	// note hit: scoring, sustains, animation, splash.
	function registerHit(i:Int, note:Note, strum:StrumNote, nc:NoteController, cfg:PlayStateConfig, songPos:Float):Void {
		var diff = Math.abs(note.strumTime - songPos);
		var rating = nc.getRatingForDiff(diff);
		scoreBeforeHit = PlayStateConfig.score;

		final event = nc.dispatchEvent('onPlayerHit',
			new PlayerHitEvent(note, rating?.name, rating != null ? nc.judge.getScoreForDiff(diff, rating) : 0, rating?.health ?? 0.0, rating?.splash == true));
		note.countHit = !event.cancelled;
		note.playHitAnim = event.playAnim;

		if (rating != null && !event.cancelled) {
			PlayStateConfig.score += event.score;
			cfg.health += event.health;
			note.rating = rating.name;
			cfg.rating = rating.name;
			PlayStateConfig.hitNotes++;
			PlayStateConfig.totalNotes++;
			PlayStateConfig.combo = nc.judge.isComboBreak(rating) ? 0 : PlayStateConfig.combo + 1;
		}

		note.wasGoodHit = true;

		var hasSustain = false;
		var sustainLength:Float = 0;
		for (sustain in nc.sustains.members) {
			if (sustain != null && sustain.alive && sustain.strum == strum && sustain.strumTime == note.strumTime) {
				sustain.wasNoteHit = true;
				if (!sustain.isSustainEnd) {
					hasSustain = true;
					sustainLength = sustain.length;
				}
			}
		}
		final hud = PlayState.instance?.controllerHUD.scoreText;
		if (hud != null && !event.cancelled)
			hud.hitSustainNotes(hasSustain, sustainLength, scoreBeforeHit, rating);

		note.kill();
		strum.playAnim('confirm$i', false);
		strum.confirmHoldTimer = -1;
		if (event.splash && !event.cancelled)
			nc.spawnSplash(strum, i, note.noteType);
	}

	inline function isSustainOnStrum(s:NoteSustain, strum:StrumNote):Bool
		return s != null && s.alive && s.mustPress && s.strum == strum && !s.isSustainEnd;

	// cpu
	public function isCPUHit(charStrums:Array<StrumNote>, noteController:NoteController, charId:String, i:Int, mustPress:Bool = false):Void {
		var note = noteController.getHittableNote(charId, i, mustPress);
		if (note != null) {
			charStrums[i].startConfirm();
			charStrums[i].applyShader(noteController.noteSkinData);
			note.wasGoodHit = true;
			note.kill();
		}
	}
}
