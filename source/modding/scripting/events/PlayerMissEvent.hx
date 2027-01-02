package modding.scripting.events;

import funkinIE.game.objects.sprites.notes.Note;

/**
 * onPlayerMiss(event). No penalty is applied upon cancellation.
 * note is null if it is a "ghost tap" or a released sustain note.
 */
@:keep
class PlayerMissEvent extends CancellableEvent {
	public var note:Null<Note>;
	public var score:Int;
	public var health:Float;
	public var playAnim:Bool = true;

	public function new(note:Null<Note>, score:Int, health:Float) {
		super();
		this.note = note;
		this.score = score;
		this.health = health;
	}
}
