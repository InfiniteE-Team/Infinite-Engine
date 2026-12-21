package core.schema.data.game.objects;

import core.schema.data.extensions.SpriteData;
import core.schema.data.song.SongConfig;
import funkinIE.game.controllers.CharacterController;
import core.assets.NoteSkinLoader;

typedef NoteSkinData = {
	var props:ObjectData;
	var ?author:String;
	var ?description:String;
	var ?colorPalette:haxe.DynamicAccess<Array<String>>;
	var ?spacing:Float;
	var ?keys:Int;
}

class NoteSkinDataConfig {
	static var cache:Map<String, NoteSkinData> = new Map();

	public static function clearCache():Void
		cache.clear();

	/**
	 * Determine which skin the song uses: player > song > global > default.
	 */
	public static function resolveName(song:SongConfig):String {
		var player = song != null ? Lambda.find(song.chars, c -> CharacterController.namesPlayer.contains(c.role)) : null;
		var name:String = null;
		if (player?.strums?.noteSkin != null && player.strums.noteSkin != '')
			name = player.strums.noteSkin;
		else if (song?.noteSkin != null)
			name = song.noteSkin;
		else
			name = core.ConfigMain.globalData?.noteSkin;

		if (name == null || !NoteSkinLoader.exists(name)) {
			Console.log('NoteSkinDataConfig: note skin "$name" not found, using ${NoteSkinLoader.DEFAULT}', true);
			name = NoteSkinLoader.DEFAULT;
		}
		return name;
	}

	/**
	 * Loads a portion of the skin (strumnotes, splashes, holdsplashes). 
	 * If it does not exist, it falls back to the current skin, and then to the default skin.
	 *
	 * @param currentSkin The song's active skin, used as a fallback.
	 */
	public static function parseNoteSkinData(skin:String, part:String, ?currentSkin:String):Null<NoteSkinData> {
		final key = '$skin|$part|$currentSkin';
		if (cache.exists(key))
			return cache.get(key);

		var data:Null<NoteSkinData> = NoteSkinLoader.read(skin, part);
		if (data == null)
			data = (currentSkin != null && skin != currentSkin) ? parseNoteSkinData(currentSkin, part,
				currentSkin) : (skin != NoteSkinLoader.DEFAULT ? NoteSkinLoader.read(NoteSkinLoader.DEFAULT, part) : null);

		cache.set(key, data);
		return data;
	}

	/**
	 * A skin for a specific character, or `fallback` if none is defined.
	 */
	public static function parseCharSkin(song:SongConfig, charId:String, fallback:String):String {
		var character = Lambda.find(song.chars, character -> character.id == charId);
		var skin:String = character?.strums?.noteSkin;
		return skin != null && skin != '' ? skin : fallback;
	}

	/**
	 * Image of a popup (rating/combo) for the skin, or null if it does not exist.
	 */
	public static function parsePopupImage(popups:Dynamic, skin:String, kind:String, key:String):Dynamic {
		var group:Dynamic = popups != null ? Reflect.field(popups, kind) : null;
		var entry:Dynamic = group != null ? Reflect.field(group, key) : null;
		if (entry?.path == null)
			return null;
		var folder:String = popups.folder ?? NoteSkinLoader.imageFolder(skin, 'popups');
		var path = Paths.image(folder + entry.path);

		return path != null ? {path: path, scale: entry.scale ?? 1.0, pixel: entry.pixel == true} : null;
	}
}
