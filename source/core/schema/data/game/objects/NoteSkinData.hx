package core.schema.data.game.objects;
import core.schema.data.extensions.SpriteData;

typedef NoteSkinData = {
	var props:ObjectData;
	var ?author:String;
	var ?description:String;
	var ?colorPalette:haxe.DynamicAccess<Array<String>>;
	var ?spacing:Float;
	var ?keys:Int;
}