package core.schema.data.song;

typedef SongData = {
	var ?lbase:Float;
	var meta:MetaData;
	var gameplay:GameplayData;
	var notes:Array<SongNote>;
}

typedef MetaData = {
	var song:String;
	var bpm:Float;
	var speed:Float;
	var ?stage:String;
	var ?countdown:String;
	var ?needVoices:Bool;
	var ?instPrefix:Null<String>;
	var ?vocPrefix:Null<String>;
	var ?vocs:Null<Array<String>>;
	var ?comboSkin:Null<String>;
}

typedef GameplayData = {
	var chars:Array<CharDataJson>;
	var events:Array<EventsData>;
	var ?ownEvents:Bool;
}

typedef CharDataJson = {
	// general
	var id:String;
	var ?name:String;
	var ?role:String;

	// song
	var ?vocals:String;

	// stages
	var ?position:Array<Float>;
	var ?camPos:Array<Float>;

	// strums song
	var strums:StrumsData;
}

typedef StrumsData = {
	var ?noteSkin:String;
	var ?position:Array<Float>;
	var ?scale:Array<Float>;
	var ?visible:Bool;
	var ?notesVisible:Bool;
}

typedef EventsData = {
	@:jcustomparse(core.schema.data.FormatJson2Obj.parseDynamic)
	@:jcustomwrite(core.schema.data.FormatJson2Obj.writeDynamic)
	var arguments:Dynamic;
	var time:Float;
	var name:String;
}

typedef NoteData = SongNote;

typedef NoteJson = {
	var l:Int; // lane
	var t:Float; // time ms
	var c:String; // character
	var ?d:Null<Int>; // length, in SongData.lbase units
	var ?type:Null<String>; // null = 'normal'
}
