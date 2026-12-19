package funkin.play.song;

@:scriptable
class Song {
	public var id:String;

	public function new(id:String) {
		this.id = id;
	}

	/**
	 * Retrieve a list of all the asset paths required to load the song.
	 *
	 * If you have a scripted class which initializes sprites, or plays sounds or something,
	 * make sure you add them here so they get cached in the loading screen.
	 *
	 * @param type The type of asset to query
	 * @param entryId The song ID, used to look up the specific assets.
	 * @param params The entry parameters, if any.
	 * @return An array of asset paths, or empty if no assets of that type are required.
	 */
	public static function queryAssets(type:String, entryId:String, ?params:Dynamic):Array<String> {
		if (type?.toLowerCase() != 'json' || entryId == null)
			return [];

		var dir = core.assets.Library.findLib('game/songs/$entryId') ?? core.assets.Library.findLib('gameplay/songs/$entryId');
		if (dir == null || !sys.FileSystem.exists(dir))
			return [];

		return [
			for (f in sys.FileSystem.readDirectory(dir))
				if ((StringTools.endsWith(f, '-metadata.json') || StringTools.endsWith(f, '-chart.json'))
					&& f != 'Animation.json'
					&& f != 'spritemap1.json') haxe.io.Path.join([dir, f])
		];
	}

	public function onCreate(e:Dynamic):Void {}

	public function onDestroy(e:Dynamic):Void {}

	public function onUpdate(e:Dynamic):Void {}

	public function onBeatHit(e:Dynamic):Void {}

	public function onStepHit(e:Dynamic):Void {}

	public function onCountdownStart(e:Dynamic):Void {}

	public function onCountdownStep(e:Dynamic):Void {}

	public function onCountdownEnd(e:Dynamic):Void {}

	public function onSongStart(e:Dynamic):Void {}

	public function onSongEnd(e:Dynamic):Void {}

	public function onSongRetry(e:Dynamic):Void {}

	public function onSongEvent(e:Dynamic):Void {}

	public function onSongLoaded(e:Dynamic):Void {}

	public function onNoteHit(e:Dynamic):Void {}

	public function onNoteMiss(e:Dynamic):Void {}

	public function onNoteIncoming(e:Dynamic):Void {}

	public function onNoteHoldDrop(e:Dynamic):Void {}

	public function onNoteGhostMiss(e:Dynamic):Void {}

	public function onPause(e:Dynamic):Void {}

	public function onResume(e:Dynamic):Void {}

	public function onGameOver(e:Dynamic):Void {}

	public function onFocusGained(e:Dynamic):Void {}

	public function onFocusLost(e:Dynamic):Void {}

	public function onScriptEvent(e:Dynamic):Void {}
}
