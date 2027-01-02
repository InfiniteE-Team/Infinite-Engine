package modding.scripting.events;

import funkinIE.game.objects.sprites.notes.Note;

/**
 * onPlayerHit(event). This can be cancelled to prevent the player 
 * from affecting combos, splashes, score, health, and animations.
 */
@:keep
class PlayerHitEvent extends CancellableEvent {
	public var note:Note;
	public var rating:Null<String>;
	public var score:Int;
	public var health:Float;
	public var splash:Bool;
	public var playAnim:Bool = true;

	public function new(note:Note, rating:Null<String>, score:Int, health:Float, splash:Bool) {
		super();
		this.note = note;
		this.rating = rating;
		this.score = score;
		this.health = health;
		this.splash = splash;
	}
}
