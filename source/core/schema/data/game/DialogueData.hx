package core.schema.data.game;

import core.schema.enums.ElementType;
import core.schema.data.extensions.AudioData;
import core.schema.data.game.StageData.StageElement;
import core.schema.data.extensions.SpriteData.ObjectData;

typedef DialogueData = {
	var elements:Array<StageElement>;
	var dialogues:Array<Shifts>;
}

typedef Shifts = {
	var shift:String;
	var time:Float;
	var dialog:String;
}
