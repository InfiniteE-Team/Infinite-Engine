package core.schema.data.game.objects;

typedef RatingData = {
	var ?name:String;
	var ?useTimingScore:Bool;
	var ratings:Array<RatingDataType>;
}

typedef RatingDataType = {
	var name:String;
	var path:String;
	var score:Int;
	var health:Float;
	var ?window:Float;
	var ?miss:Bool;
	var ?comboBreak:Bool;
	var ?splash:Bool;
}