package core.schema.data.transitions;

// assets or mods -> menus/stickers/pack/(custom name pack sticker).json
typedef StickerData = {
	var nameSkin:String;
	var id:Array<String>;

	var ?sounds:StickerSoundConfig;
	var ?scale:Null<Float>;
	var ?antialiasing:Null<Bool>;
}

typedef StickerSoundConfig = {
	// Pack folder whose sounds to use.
	var ?folder:Null<String>;

	// Filename prefix for numbered sounds (ex. "keyClick"...).
	var ?prefix:Null<String>;

	// How many numbered variants exist. Default: 9.
	var ?count:Null<Int>;

	/**
	 * Explicit list of sound names.
	 * When set, prefix + count are ignored entirely.
	 */
	var ?names:Null<Array<String>>;
}
