package modding.scripting.events;

/**
 * Base class for events that can be cancelled.
 * event.cancelled = true will prevent the default action from occurring.
 */
@:keep
class CancellableEvent {
	public var cancelled(default, null):Bool = false;

	public function new() {}

	public function cancel():Void
		cancelled = true;
}
