package core.schema.data.menus;

typedef FreeplayData = {
    var songData:Array<SongData>;
}

typedef SongData = {
    var song:String;
    var ?icon:String;
    var ?bpm:Float;
    var ?artist:String;
    var ?album:String;
	var ?stickerPack:String;
}