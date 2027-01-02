package modding.scripting.events;

/**
 * onSongEvent(event). This can be cancelled to prevent the song from 
 * triggering the event.
 */
@:keep
class SongEvent extends CancellableEvent {
	public var name:String;
	public var arguments:Dynamic;
	public var time:Float;

	public function new(name:String, arguments:Dynamic, time:Float) {
		super();
		this.name = name;
		this.arguments = arguments;
		this.time = time;
	}
}
