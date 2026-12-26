package funkin.play.notes;

import funkinIE.game.objects.sprites.notes.StrumNote;

class Strumline {
	final playerSide:Bool;

	public var isPlayer(get, set):Bool;

	public var notes(default, null):StrumlineNotes;

	public function new(isPlayer:Bool) {
		playerSide = isPlayer;
		notes = new StrumlineNotes(isPlayer);
	}

	// stays true while auto playing or scripts like Thinkpad would hit the notes themselves - JloorDev
	function get_isPlayer():Bool
		return playerSide;

	function set_isPlayer(v:Bool):Bool {
		var cfg = funkinIE.game.PlayState.instance?.config;
		if (playerSide && cfg != null)
			cfg.autoPlay = !v;
		return v;
	}

	var _alpha:Float = 1.0;

	public var alpha(get, set):Float;
	public var visible(get, set):Bool;

	function arrows():Array<StrumNote> {
		var ps = funkinIE.game.PlayState.instance;
		if (ps?.chars == null || ps.noteController == null)
			return [];
		var result:Array<StrumNote> = [];
		var side:Array<funkinIE.game.objects.sprites.Character> = playerSide ? @:privateAccess ps.chars.playerChars : @:privateAccess ps.chars.opponentChars;
		for (c in side)
			result = result.concat(ps.noteController.getCharStrums(c.id));
		return result;
	}

	public var members(get, never):Array<Dynamic>;

	function get_members():Array<Dynamic>
		return cast arrows();

	public static var INITIAL_OFFSET:Float = 0;
	public static var STRUMLINE_SIZE:Float = 104;

	public var strumlineNotes(get, never):{members:Array<StrumNote>};

	function get_strumlineNotes() {
		groupX();
		return {members: arrows()};
	}

	var _groupX:Null<Float> = null;

	function groupX():Float {
		if (_groupX == null) {
			var a = arrows();
			if (a.length == 0)
				return 0;
			// arrows sit 0.275 of an arrow inside the group, the extra 4 matches V-Slice on screen - JloorDev
			_groupX = a[0].x - 0.275 * STRUMLINE_SIZE + 4;
		}
		return _groupX;
	}

	public var width(get, never):Float;

	function get_width():Float {
		var a = arrows();
		return a.length > 0 ? a[a.length - 1].x + a[a.length - 1].width - a[0].x : 0;
	}

	public var scrollSpeed(get, never):Float;

	function get_scrollSpeed():Float {
		var ps = funkinIE.game.PlayState.instance;
		var side:Array<funkinIE.game.objects.sprites.Character> = [];
		if (ps?.chars != null)
			side = playerSide ? @:privateAccess ps.chars.playerChars : @:privateAccess ps.chars.opponentChars;
		var line = side.length > 0 ? ps.noteController?.getStrumline(side[0].id) : null;
		return line?.scrollSpeed ?? ps?.noteController?.scrollSpeed ?? 1.0;
	}

	public var isDownscroll(get, never):Bool;

	function get_isDownscroll():Bool
		return SaveData.data.downscroll == true;

	public var showNotesplash:Bool = false;
	public var noteStyle:funkin.play.notes.notestyle.NoteStyle = new funkin.play.notes.notestyle.NoteStyle('funkin');
	public var onNoteIncoming:flixel.util.FlxSignal.FlxTypedSignal<Dynamic->Void> = new flixel.util.FlxSignal.FlxTypedSignal<Dynamic->Void>();
	public var holdNotes:Array<Dynamic> = [];
	public var noteSplashes:{members:Array<Dynamic>} = {members: []};

	public function hitNote(note:Dynamic, ?removeNote:Bool):Void {}

	public function playNoteSplash(direction:Int):Void {}

	public function getXPos(direction:Int):Float {
		var s = getByIndex(direction);
		return s != null ? s.x - x : 0;
	}

	public function getByIndex(index:Int):StrumNote {
		var a = arrows();
		if (index < 0 || index >= a.length)
			return null;
		return a[index];
	}

	public function getByDirection(direction:Int):StrumNote {
		return getByIndex(direction);
	}

	public function playStatic(direction:Int):Void {
		var s = getByIndex(direction);
		if (s != null)
			s.playAnim('static', true);
	}

	public function playPress(direction:Int):Void {
		var s = getByIndex(direction);
		if (s != null)
			s.playAnim('pressed', false);
	}

	public function playConfirm(direction:Int):Void {
		var s = getByIndex(direction);
		if (s != null)
			s.playAnim('confirm', true);
	}

	var _fallbackX:Float = 0;
	var _fallbackY:Float = 0;

	public var x(get, set):Float;

	function get_x():Float {
		var sl = getStrumlineBase();
		return sl != null ? sl.x : _fallbackX;
	}

	function set_x(v:Float):Float {
		_fallbackX = v;
		var sl = getStrumlineBase();
		if (sl != null)
			sl.x = v;
		return v;
	}

	public var y(get, set):Float;

	function get_y():Float {
		var sl = getStrumlineBase();
		return sl != null ? sl.y : _fallbackY;
	}

	function set_y(v:Float):Float {
		_fallbackY = v;
		var sl = getStrumlineBase();
		if (sl != null)
			sl.y = v;
		return v;
	}

	function getStrumlineBase():funkinIE.game.objects.sprites.notes.Strumline {
		var ps = funkinIE.game.PlayState.instance;
		if (ps?.chars == null || ps.noteController == null)
			return null;
		var side = playerSide ? @:privateAccess ps.chars.playerChars : @:privateAccess ps.chars.opponentChars;
		return side.length > 0 ? ps.noteController.getStrumline(side[0].id) : null;
	}

	function get_alpha():Float {
		var sl = getStrumlineBase();
		return sl != null ? sl.alpha : _alpha;
	}

	function set_alpha(v:Float):Float {
		_alpha = v;
		var sl = getStrumlineBase();
		if (sl != null)
			sl.alpha = v;
		return v;
	}

	function get_visible():Bool {
		var sl = getStrumlineBase();
		return sl != null ? sl.alpha > 0 : _alpha > 0;
	}

	function set_visible(v:Bool):Bool {
		var sl = getStrumlineBase();
		if (sl != null)
			sl.alpha = v ? _alpha : 0;
		return v;
	}
}

class StrumlineNotes {
	var isPlayer:Bool;
	var _alpha:Float = 1;
	var _visible:Bool = true;

	public function new(isPlayer:Bool) {
		this.isPlayer = isPlayer;
	}

	public var alpha(get, set):Float;
	public var visible(get, set):Bool;

	function each(f:flixel.FlxSprite->Void):Void {
		var nc = funkinIE.game.PlayState.instance?.noteController;
		if (nc == null)
			return;
		var groups:Array<Array<Dynamic>> = [cast nc.notes.members, cast nc.sustains.members];
		for (group in groups)
			for (n in group)
				if (n != null && n.alive && Reflect.field(n, 'mustPress') == isPlayer)
					f(n);
	}

	function get_alpha():Float
		return _alpha;

	function set_alpha(v:Float):Float {
		_alpha = v;
		each(n -> n.alpha = v);
		return v;
	}

	function get_visible():Bool
		return _visible;

	function set_visible(v:Bool):Bool {
		_visible = v;
		each(n -> n.visible = v);
		return v;
	}
}
