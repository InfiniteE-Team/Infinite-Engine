package core.schema.data.transitions;

import core.system.Memory;

/**
 * Resolves asset paths for a sticker pack by name.
 * The pack JSON lives at:
 *   assets/menus/stickers/(packName)/(packName).json
 *   mods/<mod>/menus/stickers/(packName)/(packName).json
 */
class StickerPack {
	public var data:StickerData;
	public var packName:String;

	var soundFolder:String;
	var soundNames:Array<String>;

	static inline var DEFAULT_PREFIX:String = "keyClick";
	static inline var DEFAULT_COUNT:Int = 9;

	public function new(packName:String) {
		this.packName = packName;
		this.data = loadData(packName);
		resolveSounds();
	}

	static function loadData(name:String):StickerData {
		var path = FormatJson.readJson(Paths.getPath('menus/stickers/$name/$name', 'json'));
		return path;
	}

	/**
	 * Pre-compute the two sound-resolution fields once so every call to
	 * randomClickSound() is a simple array lookup with no branching.
	 */
	function resolveSounds():Void {
		final config = (data != null) ? data.sounds : null;
		soundFolder = (config != null && config.folder != null && config.folder != '') ? config.folder : packName;

		if (config != null && config.names != null && config.names.length > 0)
			soundNames = config.names.copy();
		else {
			var prefix = (config != null && config.prefix != null && config.prefix != '') ? config.prefix : DEFAULT_PREFIX;
			var count = (config != null && config.count != null && config.count > 0) ? config.count : DEFAULT_COUNT;
			soundNames = [];
			for (i in 1...(count + 1))
				soundNames.push('$prefix$i');
		}

		for (name in soundNames)
			Memory.keep(Paths.getPath('menus/stickers/$soundFolder/$name', 'sound'));
	}

	public function graphicPath(id:String):String {
		var path = Paths.getPath('menus/stickers/${data.nameSkin}/$id', 'image');
		if (path != null)
			Memory.keep(path);
		return path;
	}

	// Returns a random sticker id from the pack, or null if the list is empty.
	public function randomId():String {
		if (data == null || data.id == null || data.id.length == 0)
			return null;
		return data.id[FlxG.random.int(0, data.id.length - 1)];
	}

	public function randomClickSound():String {
		if (soundNames == null || soundNames.length == 0)
			return null;
		var name = soundNames[FlxG.random.int(0, soundNames.length - 1)];
		return Paths.getPath('menus/stickers/$soundFolder/$name', 'sound');
	}

	public function stickerScale():Float {
		if (data != null && data.scale != null)
			return data.scale;
		return 1.0;
	}

	public function stickerAntialiasing():Bool {
		if (data != null && data.antialiasing != null)
			return data.antialiasing;
		return true;
	}
}
