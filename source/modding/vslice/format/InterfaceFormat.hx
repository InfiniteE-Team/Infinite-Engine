package modding.vslice.format;

import core.schema.data.game.objects.CharacterData;

interface InterfaceFormat {
	public function isActive():Bool;

	public function pathCandidates(file:String, modRoot:String, baseRoot:String):Array<String>;

	public function ownsPath(path:String, baseRoot:String):Bool;

	public function chart(song:String):Dynamic;

	public function metadata(song:String):Dynamic;

	public function baseMetadata(song:String, diff:String):Dynamic;

	public function applyMeta(raw:Dynamic, meta:Dynamic):Void;

	public function difficulties(song:String):Array<String>;

	public function character(path:String):Null<CharacterData>;

	public function skipsHxc():Bool;
}
