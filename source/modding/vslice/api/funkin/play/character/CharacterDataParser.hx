package funkin.play.character;

import funkinIE.game.objects.sprites.Character;
import core.schema.data.game.objects.CharacterData;

class CharacterDataParser {
	public static function fetchCharacter(id:String):Dynamic
		return BaseCharacter.wrap(new Character('vslice-$id', id));

	/**
	 * Load a character's JSON file and parse its data.
	 *
	 * @param charId The character to load.
	 * @return The character data, or null if validation failed.
	 */
	public static function parseCharacterData(charId:String):Null<CharacterData>
		return CharacterDataConfig.parseCharacterData(charId);
}
