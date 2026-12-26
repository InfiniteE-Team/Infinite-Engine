package modding.scripting;

enum abstract ScriptHooks(String) from String to String {
	var ON_CREATE = "onCreate";
	var POST_CREATE = "postCreate";
	var ON_UPDATE = "onUpdate";
	var POST_UPDATE = "postUpdate";
	var ON_DESTROY = "onDestroy";
	var ON_PAUSE = "onPause";
	var ON_RESUME = "onResume";
	var ON_COUNTDOWN = "onCountdown";
	var ON_START_SONG = "onSongStart";
	var ON_END_SONG = "onSongEnd";
	var ON_BEAT_HIT = "onBeatHit";
	var ON_STEP_HIT = "onStepHit";

	static final ALIASES:Map<ScriptHooks, Array<String>> = [
		ON_CREATE => [ON_CREATE, "create", "onLoad"],
		POST_CREATE => [POST_CREATE, "onPostCreate", "loaded"],
		ON_UPDATE => [ON_UPDATE, "update"],
		POST_UPDATE => [POST_UPDATE, "onPostUpdate"],
		ON_DESTROY => [ON_DESTROY, "destroy", "onUnload"],
		ON_PAUSE => [ON_PAUSE, "pause"],
		ON_RESUME => [ON_RESUME, "resume"],
		ON_COUNTDOWN => [ON_COUNTDOWN, "countdown"],
		ON_START_SONG => [ON_START_SONG, "onSongStart", "postSongStart", "startSong"],
		ON_END_SONG => [ON_END_SONG, "onEndSong", "endSong", "finish"],
		ON_BEAT_HIT => [ON_BEAT_HIT, "postBeatHit", "beatHit"],
		ON_STEP_HIT => [ON_STEP_HIT, "stepHit"],
	];

	public inline function getAliases():Array<String>
		return ALIASES.get(this) ?? [this];
}
