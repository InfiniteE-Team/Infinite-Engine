package funkin.play;

class PlayStatePlaylist {
	public static var isStoryMode(get, never):Bool;
	public static var campaignId:String = null;
	public static var campaignTitle:String = null;
	public static var campaignScore:Int = 0;
	public static var campaignDifficulty:String = 'normal';
	// the engine list itself, so a script that swaps the next song really changes it - JloorDev
	public static var playlistSongIds(get, never):Array<String>;

	static function get_isStoryMode():Bool
		return funkinIE.game.PlayStateConfig.isStoryMode;

	static function get_playlistSongIds():Array<String>
		return funkinIE.game.PlayStateConfig.storyPlaylist;

	public static function reset():Void {
		campaignId = campaignTitle = null;
		campaignScore = 0;
		campaignDifficulty = 'normal';
	}
}
