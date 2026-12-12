package modding.scripting.external;

import funkinIE.game.Song;
import funkinIE.game.PlayState;
import modding.scripting.ScriptHandler;
import modding.scripting.interp.GameInterp;

class ExtensionSong {
	public static function findSongScript(handler:ScriptHandler):Null<Song> {
		for (script in handler) {
			final interp = Std.downcast(script.interp, GameInterp);
			if (interp != null)
				interp.setContext(PlayState.instance);

			for (name => value in script.variables) {
				if (!Reflect.isFunction(value))
					continue;
				try {
					final instance = Type.createInstance(value, []);
					if (Std.isOfType(instance, Song)) {
						script.variables.set("__songInstance", instance);

						for (field in Type.getInstanceFields(Type.getClass(instance))) {
							final fn = Reflect.field(instance, field);
							if (Reflect.isFunction(fn))
								script.variables.set(field, fn);
						}
						return cast instance;
					}
				} catch (e)
					continue;
			}
		}
		return null;
	}
}
