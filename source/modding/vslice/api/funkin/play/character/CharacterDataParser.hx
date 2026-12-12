package funkin.play.character;

import funkinIE.game.objects.sprites.Character;

class CharacterDataParser {
	public static function fetchCharacter(id:String):Dynamic
		return BaseCharacter.wrap(new Character('vslice-$id', id));
}
