package modding.vslice.format;

import modding.vslice.VSliceUtil;
import core.schema.data.game.objects.CharacterData;

class VSliceFormat implements InterfaceFormat {
	static var registered:Bool = false;

	public static function init():Void {
		if (registered)
			return;
		registered = true;
		VSliceUtil.register(new VSliceFormat());
	}

	public function new() {}

	public function isActive():Bool
		return VSlice.isActive();

	public function skipsHxc():Bool
		return true;

	public function pathCandidates(file:String, modRoot:String, baseRoot:String):Array<String>
		return VSlicePaths.candidates(file, modRoot, baseRoot);

	public function ownsPath(path:String, baseRoot:String):Bool
		return VSlicePaths.ownsPath(path, baseRoot);

	public function chart(song:String):Dynamic
		return VSliceSongs.chart(song);

	public function metadata(song:String):Dynamic
		return VSliceSongs.metadata(song);

	public function difficulties(song:String):Array<String>
		return VSliceSongs.difficulties(song);

	public function character(path:String):Null<CharacterData>
		return VSliceCharacters.readCharacter(path);

	public function baseMetadata(song:String, diff:String):Dynamic {
		var diffMeta:String = (diff != 'easy' && diff != 'normal' && diff != 'hard') ? '-$diff' : '';
		var path = Paths.getPath('songs/$song/$song-metadata$diffMeta', 'json') ?? Paths.getPath('game/songs/$song/$song-metadata$diffMeta', 'json');
		if (path != null && Paths.exists(path)) {
			var meta:Dynamic = FormatJson.readJson(path);
			if (meta != null) {
				Console.log('SongData: V-Slice metadata loaded from $path');
				return meta;
			}
		}
		return null;
	}

	public function applyMeta(raw:Dynamic, meta:Dynamic):Void {
		if (meta.songName != null)
			Reflect.setField(raw, '_songName', meta.songName);

		if (meta.timeChanges != null) {
			var tc:Array<Dynamic> = cast meta.timeChanges;
			if (tc.length > 0 && tc[0].bpm != null)
				Reflect.setField(raw, '_bpm', tc[0].bpm);
		}

		if (meta.playData != null) {
			var pd:Dynamic = meta.playData;
			if (pd.stage != null)
				Reflect.setField(raw, '_stage', pd.stage);
			if (pd.noteStyle != null)
				Reflect.setField(raw, '_noteStyle', pd.noteStyle);

			if (pd.characters != null) {
				var ch:Dynamic = pd.characters;
				if (ch.player != null)
					Reflect.setField(raw, '_player', ch.player);
				if (ch.opponent != null)
					Reflect.setField(raw, '_opponent', ch.opponent);
				if (ch.girlfriend != null)
					Reflect.setField(raw, '_girlfriend', ch.girlfriend);

				if (ch.instrumental != null && ch.instrumental != '')
					Reflect.setField(raw, '_instPrefix', '-' + Std.string(ch.instrumental));

				if (ch.vocals != null && ch.vocals != '')
					Reflect.setField(raw, '_vocPrefix', Std.string(ch.vocals));

				var playerVocs:Array<Dynamic> = ch.playerVocals != null ? cast ch.playerVocals : [];
				var opponentVocs:Array<Dynamic> = ch.opponentVocals != null ? cast ch.opponentVocals : [];
				if (playerVocs.length > 0 || opponentVocs.length > 0) {
					var stems:Array<String> = [
						'',
						playerVocs.length > 0 ? 'Voices-' + Std.string(playerVocs[0]) : '',
						opponentVocs.length > 0 ? 'Voices-' + Std.string(opponentVocs[0]) : ''
					];
					Reflect.setField(raw, '_vocs', stems);
				}
			}
		}
	}
}
