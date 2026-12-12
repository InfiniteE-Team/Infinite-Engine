package funkin.save;

class Save {
	public static var instance(get, never):Save;
	static var _instance:Save;

	static function get_instance():Save
		return _instance ??= new Save();

	public var modOptions:Map<String, Dynamic> = new Map();

	function new() {}
}
