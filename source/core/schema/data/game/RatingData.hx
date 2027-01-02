package core.schema.data.game;

import core.schema.data.extensions.SpriteData.ObjectData;
import core.schema.data.extensions.TweenData;

typedef RatingData = {
	var ?name:String;
	var ?useTimingScore:Bool;
	var ?skin:ComboSkinData;
	var ratings:Array<RatingDataType>;
}

typedef ComboSkinData = {
	var ?folder:String;
	var ?antialiasing:Bool;
	var ?rating:PopupData;
	var ?numbers:NumberData;
	var ?miss:PopupData;
}

typedef PopupData = {
	> ObjectData,
	var ?tween:TweenData;
}

typedef NumberData = {
	> PopupData,
	var ?spacing:Float;
	var ?minCombo:Int;
	var ?minDigits:Int;
}

typedef RatingDataType = {
	> PopupData,
	var score:Int;
	var health:Float;
	var ?window:Float;
	var ?miss:Bool;
	var ?comboBreak:Bool;
	var ?splash:Bool;
}
