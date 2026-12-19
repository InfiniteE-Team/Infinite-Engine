package core.rhythm;

class RhythmCore {
	public static var bpm:Float = 100.0;
	public static var crochet:Float = 600.0;
	public static var stepInMs:Float = 150;

	public static var songPosition:Float = 0;

	public static var bpmChanges:Array<Float> = [];

	public static var timeSignatures:Array<Int> = [];

	public static function changeBPM(newBPM:Float):Void {
		bpm = newBPM;
		crochet = 60000.0 / bpm;
		stepInMs = crochet * 0.25;
	}

	public static function getBeatTimeInMs(beat:Float):Float
		return beat * RhythmCore.crochet;

	public static function getStepTimeInMs(step:Float):Float
		return step * RhythmCore.stepInMs;

	public static function pause(songAudio:funkinIE.game.audio.SongAudio):Void {
		FlxG.sound.pause();
		if (songAudio.inst != null)
			songAudio.inst.pause();
		if (songAudio.vocals != null)
			songAudio.vocals.pause();
	}

	public static function resume(songAudio:funkinIE.game.audio.SongAudio):Void {
		FlxG.sound.resume();
		if (songAudio.inst != null)
			songAudio.inst.resume();
		if (songAudio.vocals != null)
			songAudio.vocals.resume();
	}

	public static function reset(bpm:Float):Void {
		songPosition = 0;
		changeBPM(bpm);
	}
}
