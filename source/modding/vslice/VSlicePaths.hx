package modding.vslice;

import haxe.io.Path;

class VSlicePaths {
	static final FILES:Map<String, String> = [
		'meta' => '_polymod_meta.json',
		'merge' => '_merge/{rel}',
		// songs
		'chart' => 'data/songs/{id}/{id}-chart.json',
		'metadata' => 'data/songs/{id}/{id}-metadata.json',
		// new version 0.9.0 or PREVIEW #4/#5
		'chartNew' => 'gameplay/songs/{id}/{id}-chart.json',
		'metadataNew' => 'gameplay/songs/{id}/{id}-metadata.json',
		'songsDirNew' => 'gameplay/songs',
		// levels
		'levelsDir' => 'data/levels',
		'level' => 'data/levels/{file}',
		'album' => 'data/ui/freeplay/albums/{id}.json',
		// levels 0.9.0
		'levelsDirNew' => 'ui/story-mode/levels',
		'levelNew' => 'ui/story-mode/levels/{file}',
		'albumNew' => 'ui/freeplay/albums/{id}.json',
		// character
		'character' => 'data/characters/{id}.json',
		'characterNew' => 'gameplay/characters/{id}/{id}.json', // new version 0.9.0 or PREVIEW #4/#5
		'characterBase' => 'game/characters/{id}/{id}.json',
		// icons
		'icon' => 'icons/icon-{id}',
		'iconNew' => 'gameplay/characters/{id}/icon-{id}', // new version 0.9.0 or PREVIEW #4/#5
		'iconBase' => 'game/characters/{id}/{id}',
		// stages
		'stagesDir' => 'data/stages',
		'stagesDirNew' => 'gameplay/stages',
		'stage' => 'data/stages/{id}.json',
		'stageNew' => 'gameplay/stages/{id}/{id}.json',
		'stageBase' => 'game/stages/{id}/{id}.json',
		'stageScriptNew' => 'gameplay/stages/{id}/{id}',
		'stageScriptBase' => 'game/stages/{id}/{id}',
		'stageSoundsNew' => 'gameplay/stages/{id}/sounds',
		// shaders
		'shadersNew' => 'ui/shaders/{path}.frag',
		'shaders' => 'shaders/{path}.frag',
		// noteStyles
		'notestylesDir' => 'data/notestyles',
		'notestylesDirNew' => 'gameplay/notestyles',
		'notestyle' => 'data/notestyles/{id}.json',
		'notestyleNew' => 'gameplay/notestyles/{id}/{id}.json',
	];

	static final REDIRECTS:Array<{from:String, to:Array<String>}> = [
		// character
		{from: 'data/characters', to: ['gameplay/characters', 'data/characters']},
		{
			from: 'game/characters',
			to: [
				'gameplay/characters',
				'data/characters',
				'shared/images/characters',
				'images/characters',
				'shared/images',
				'images',
				'@base/vslice/characters'
			]
		},
		{from: 'characters', to: ['gameplay/characters', 'characters']},
		// noteStyles
		{from: 'data/notestyles', to: ['gameplay/notestyles', 'data/notestyles']},
		{from: 'notestyles', to: ['gameplay/notestyles', 'notestyles']},
		// stages
		{from: 'data/stages', to: ['gameplay/stages', 'data/stages']},
		{
			from: 'game/stages',
			to: [
				'gameplay/stages',
				'data/stages',
				'shared/images',
				'images',
				'@base/vslice/stages'
			]
		},
		{from: 'stages', to: ['gameplay/stages', 'stages']},
		{from: 'icons', to: ['images/icons', 'shared/images/icons', 'icons']},
		// general
		{from: '', to: ['shared/', 'gameplay/', 'ui/', 'shared/images/', 'images/']},
		{from: 'game/', to: ['data/', 'gameplay/', 'ui/', '@base/vslice/']}
	];

	static var dirCache:Map<String, Array<String>> = new Map();

	public static function clearCache():Void
		dirCache.clear();

	static function getSubdirs(base:String):Array<String> {
		if (dirCache.exists(base))
			return dirCache.get(base);
		var dirs:Array<String> = [];
		#if sys
		if (sys.FileSystem.exists(base) && sys.FileSystem.isDirectory(base)) {
			for (entry in sys.FileSystem.readDirectory(base)) {
				var full = Path.join([base, entry]);
				if (sys.FileSystem.isDirectory(full))
					dirs.push(full);
			}
		}
		#end
		dirCache.set(base, dirs);
		return dirs;
	}

	public static function rel(key:String, ?vars:Map<String, String>):String {
		var pattern = FILES.get(key);
		if (pattern == null)
			throw 'VSlicePaths: unknown key "$key"';
		if (vars != null)
			for (k => v in vars)
				pattern = StringTools.replace(pattern, '{$k}', v);
		return pattern;
	}

	public static function remap(key:String, pattern:String):Void
		FILES.set(key, pattern);

	public static function candidates(file:String, modRoot:String, baseRoot:String):Array<String> {
		var out:Array<String> = [];
		for (r in REDIRECTS) {
			if (!StringTools.startsWith(file, r.from))
				continue;
			var rest = file.substr(r.from.length);
			if (StringTools.startsWith(rest, '/'))
				rest = rest.substr(1);
			var fileName = Path.withoutDirectory(rest);
			for (t in r.to) {
				final base = StringTools.startsWith(t, '@base/') ? Path.join([baseRoot, t.substr(6)]) : Path.join([modRoot, t]);
				out.push(Path.join([base, rest]));

				if (r.from == 'game/stages' || r.from == 'data/stages') {
					for (dir in getSubdirs(base)) {
						out.push(Path.join([dir, rest]));
						if (fileName != rest)
							out.push(Path.join([dir, fileName]));
					}
				}
			}
		}
		if (!StringTools.startsWith(file, 'game/') && !StringTools.startsWith(file, 'data/')) {
			for (sub in ['gameplay/stages', 'data/stages', 'gameplay/characters', 'data/characters']) {
				var base = Path.join([modRoot, sub]);
				for (dir in getSubdirs(base)) {
					out.push(Path.join([dir, file]));
					// 0.9.0 keeps the assets next to the character json, without the images/ prefix
					var bare = StringTools.startsWith(file, 'images/') ? file.substr(7) : file;
					if (bare != file)
						out.push(Path.join([dir, bare]));
					var seg = bare.split('/')[0];
					if (seg == Path.withoutDirectory(dir) && bare.length > seg.length)
						out.push(Path.join([dir, bare.substr(seg.length + 1)]));
				}
			}
		}
		return out;
	}

	public static function ownsPath(path:String, baseRoot:String):Bool
		return StringTools.startsWith(path, '$baseRoot/vslice/');
}
