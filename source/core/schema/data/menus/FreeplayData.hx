package core.schema.data.menus;

import core.assets.Paths;
#if V_SLICE_SUPPORT
import modding.vslice.VSlice;
import modding.vslice.VSliceSongs;
#end

typedef FreeplayData = {
	var songData:Array<SongData>;
}

typedef SongData = {
	var song:String;
	var ?icon:String;
	var ?bpm:Float;
	var ?artist:String;
	var ?album:String;
	var ?stickerPack:String;
}

class FreeplayDataConfig {
	/**
	 * Load the freeplay song list JSON and parse its data.
	 *
	 * @return The freeplay data, or `null` if the JSON path could not be resolved.
	 */
	public static function parseFreeplayData():Null<FreeplayData> {
		#if V_SLICE_SUPPORT
		if (VSlice.isActive())
			return VSliceSongs.freeplay();
		#end

		final jsonPath:Null<String> = Paths.json('game/songs/listSong');
		if (jsonPath == null || !Paths.exists(jsonPath))
			return null;

		return FormatJson.readJson(jsonPath);
	}
}
