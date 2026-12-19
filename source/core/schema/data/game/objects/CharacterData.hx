package core.schema.data.game.objects;

import core.assets.Library;
#if V_SLICE_SUPPORT
import modding.vslice.format.VSliceFormat;
import modding.vslice.VSliceUtil;
#end
import core.schema.data.extensions.SpriteData;

typedef CharacterData = {
	var ?name:String;
	var meta:MetaData;
	var ?gameplay:GameplayData;
	var render:RenderData;
	var ?icon:IconData;
}

// meta for chars
typedef MetaData = {
	var ?isPlayer:Bool;
	var ?flipAsPlayer:Bool;
}

// gameplay for chars
typedef GameplayData = {
	var position:Array<Float>;
	var cameraOffset:Array<Float>;
	var ?death:CharDeath;

	var ?idleAfterSing:Bool;
	var ?singTime:Float;
}

typedef CharDeath = {
	var ?character:String;
	var ?sound:String;
	var ?music:String;
	var ?endSound:String;
}

// render for chars
typedef RenderData = {
	var layers:Array<ObjectData>;
}

// icons for chars
typedef IconData = {
	var ?props:ObjectData;
	var ?bumpInBeats:Bool;
	var ?stepTempo:Float;
	var ?healthBarColor:String;
	var ?size:Float;
}

class CharacterDataConfig {
	/**
	 * Load a character's JSON file and parse its data.
	 *
	 * @param charId The character to load.
	 * @return The character data, or a valid fallback if validation failed.
	 */
	public static function parseCharacterData(charId:String):Null<CharacterData> {
		final basePath = 'game/characters/$charId/$charId';
		final libPath = Library.findLib('$basePath.json');
		final path = (libPath != null && Paths.exists(libPath)) ? basePath : 'data/characters/$charId';

		var charData:Null<CharacterData> = VSliceUtil.readCharacter(Paths.getPath(path, JSON));

		if (charData == null || charData.render == null || charData.gameplay == null)
			charData = VSliceUtil.readCharacter(Paths.getPath('game/characters/infinite/infinite', JSON));

		return charData ?? FormatJson.getCharDataPlaceholder();
	}
}
