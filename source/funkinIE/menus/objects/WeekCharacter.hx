package funkinIE.menus.objects;

import core.schema.data.extensions.SpriteData;

class WeekCharacter extends core.graphics.sprites.FunkinSprite {
	var character:String = 'bf';
	var wCharacterData:ObjectData;

	public function new(x:Float, y:Float, ?character:String = 'bf', ?props:ObjectData) {
		super();
		this.x = x;
		this.y = y;
		this.character = character;
		setPosition(x, y);
		if (props != null)
			wCharacterData = props;
		else
			loadJson();

		if (character != '')
			loadSprite(character);
		else
			visible = false;
	}

	public function loadSprite(?character:String = 'bf') {
		loadProps(wCharacterData, 'menus/storymenu/chars');
		dance();
	}

	var danced:Bool = false;

	override public function dance() {
		if (character == '')
			return;

		if (existsAnim('danceLeft') && existsAnim('danceRight')) {
			danced = !danced;
			playAnim(danced ? 'danceLeft' : 'danceRight', true);
		} else
			playAnim('idle', true);
	}

	public function loadJson() {
		if (character == '')
			return;

		wCharacterData = FormatJson.readJson(Paths.getPath('menus/storymenu/chars/$character', 'json'));
	}

	public function acceptWeek() {
		if (character == '')
			return;

		if (existsAnim('confirm'))
			playAnim('confirm', true);
	}
}
