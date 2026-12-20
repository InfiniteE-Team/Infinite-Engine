package funkinIE.game.objects.sprites.notes;

import sys.FileSystem;
import core.assets.Library;
import modding.mods.ModsRegistry;
#if V_SLICE_SUPPORT
import modding.vslice.VSliceNoteStyles;
#end

// Note skins as one package per name: game/noteskins/<skin>/ holds strumnotes, splashes, holdsplashes and, optional,
// popups (rating and combo images) and countdown. A "vslice-<id>" skin is a V-Slice notestyle converted on read -JloorDev
class NoteSkins {
	public static inline final DEFAULT:String = 'default';

	static var converted:Map<String, Dynamic> = new Map();

	public static function read<T>(skin:String, part:String):Null<T> {
		if (skin == null || skin == '')
			skin = DEFAULT;

		#if V_SLICE_SUPPORT
		if (StringTools.startsWith(skin, VSliceNoteStyles.PREFIX)) {
			var key = '${ModsRegistry.currentMod}|$skin|$part';
			if (!converted.exists(key))
				converted.set(key, VSliceNoteStyles.convert(skin.substr(VSliceNoteStyles.PREFIX.length), part));
			return converted.get(key);
		}
		#end
		return FormatJson.readJson(Paths.getPath('game/noteskins/$skin/$part/$part', 'json'));
	}

	public static function exists(skin:String):Bool
		return read(skin, 'strumnotes') != null;

	public static function imageFolder(skin:String, part:String):String {
		return #if V_SLICE_SUPPORT StringTools.startsWith(skin ?? '', VSliceNoteStyles.PREFIX) ? '' : #end
		'game/noteskins/$skin/$part/';
	}

	public static function list():Array<String> {
		var folders = ['${Library.baseFolder}/game/noteskins'];
		if (ModsRegistry.onMod && ModsRegistry.currentMod != null && ModsRegistry.currentMod != '')
			folders.push('${Library.modsFolder}/${ModsRegistry.currentMod}/game/noteskins');

		var names:Array<String> = [];

		for (folder in folders) {
			if (!Paths.exists(folder) || !FileSystem.isDirectory(folder))
				continue;
			for (name in FileSystem.readDirectory(folder))
				if (!names.contains(name) && Paths.exists('$folder/$name/strumnotes.json'))
					names.push(name);
		}

		names.sort(Reflect.compare);
		#if V_SLICE_SUPPORT
		names = names.concat(VSliceNoteStyles.list());
		#end
		return names;
	}
}
