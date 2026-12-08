package funkinIE.game;

@:scriptable
class Song implements modding.scripting.PlayStateHooks {
	var state:PlayState;

	public function new(state:PlayState) {
		this.state = state;
	}

	public function call(name:String, args:Array<Dynamic>):Dynamic {
		var field = Reflect.field(this, name);
		if (field != null && Reflect.isFunction(field)) {
			return Reflect.callMethod(this, field, args);
		}
		return null;
	}

	public function callCancellable(name:String, args:Array<Dynamic>):Bool {
		var result:Dynamic = call(name, args);
		if (result == true)
			return true;
		if (result == 1)
			return true;
		return false;
	}

	public function onCreate() {}

	public function postCreate() {}

	public function onUpdate(elapsed:Float) {}

	public function onDestroy() {}

	public function onPause() {}

	public function onResume() {}

	public function onCountdown() {}

	public function onEndSong() {}

	public function onBeatHit(beat:Float) {}

	public function onStepHit(step:Int) {}

	function add(obj)
		return state.add(obj);

	function remove(obj)
		return state.remove(obj);
}
