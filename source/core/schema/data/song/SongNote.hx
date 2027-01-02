package core.schema.data.song;

import core.schema.data.song.SongData.NoteJson;

/**
 * In-memory, "d" is always in milliseconds ("lbase = 1"); see "toMs()"".
 * Note: In the JSON representation, the fields remain "{l, t, c, d, type}"".
 */
abstract SongNote(NoteJson) from NoteJson to NoteJson {
	public var lane(get, set):Int;
	public var time(get, set):Float;
	public var char(get, set):String;
	public var length(get, set):Float; // ms
	public var type(get, set):String;

	inline function get_lane():Int
		return this.l;

	inline function set_lane(value:Int):Int
		return this.l = value;

	inline function get_time():Float
		return this.t;

	inline function set_time(value:Float):Float
		return this.t = value;

	inline function get_char():String
		return this.c;

	inline function set_char(value:String):String
		return this.c = value;

	inline function get_length():Float
		return this.d ?? 0;

	function set_length(value:Float):Float {
		this.d = Math.round(value);
		return this.d;
	}

	inline function get_type():String
		return this.type ?? 'normal';

	inline function set_type(value:String):String
		return this.type = value;

	@:from static function fromReadable<T:Float, L:Float>(n:{
		char:String,
		lane:Int,
		time:T,
		length:L,
		?type:String
	}):SongNote
		return {
			c: n.char,
			l: n.lane,
			t: n.time,
			d: Math.round(n.length),
			type: n.type
		};

	public static function toMs(notes:Array<SongNote>, lbase:Null<Float>):Void {
		if (lbase == null || lbase <= 0 || lbase == 1)
			return;

		for (note in notes)
			note.length = note.length * lbase;
	}
}
