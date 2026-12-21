package core.assets.loading;

import core.schema.data.song.SongConfig;
import core.schema.data.game.objects.*;
import core.schema.data.extensions.SpriteData.AnimData;
import core.assets.NoteSkinLoader;

/**
 * Works out which assets a song needs.
 */
class SongAssets {
	public static function forSong(songFolder:String, curDifficulty:Int = 0):AssetQueue {
		var queue = new AssetQueue();
		collectSong(queue, songFolder, curDifficulty);
		return queue;
	}

	public static function collectSong(queue:AssetQueue, songFolder:String, curDifficulty:Int):Void {
		var song:Null<SongConfig> = new SongConfig();
		song.configSong(songFolder, core.rhythm.DiffsUtils.difficulties[curDifficulty]);

		if (song.songData == null)
			return;

		stage(queue, song.stage ?? 'stage');

		for (charData in song.chars)
			character(queue, charData.name ?? charData.id);

		if (song.songData.gameplay?.events != null) {
			for (event in song.songData.gameplay.events) {
				if (event.name == 'Change Character') {
					var newChar:Null<String> = event.arguments != null ? Reflect.field(event.arguments, 'newCharacter') : null;
					if (newChar != null)
						character(queue, newChar);
				}
			}
		}

		var noteSkin = song.noteSkin ?? 'default';
		noteSkinAssets(queue, noteSkin);
		splash(queue, noteSkin);
		countdown(queue, song.countdown ?? 'default', noteSkin);
		audio(queue, song, songFolder);
	}

	static inline function join(folder:String, file:String):String
		return folder == '' ? file : '$folder/$file';

	public static function splash(queue:AssetQueue, skinName:String):Void {
		var splashData:Null<NoteSkinData> = NoteSkinLoader.read(skinName, 'splashes');
		if (splashData != null && splashData.props != null && splashData.props.path != null) {
			var folder = splashData.props.folder ?? 'game/noteskins/$skinName/splashes';
			queue.image(join(folder, splashData.props.path));
		}
	}

	public static function countdown(queue:AssetQueue, countdownName:String, noteSkin:String):Void {
		var imageFolder = 'game/ui/countdown/$countdownName';
		var countData:CountdownData = null;

		if (countdownName == 'default') {
			var fromSkin:CountdownData = NoteSkinLoader.read(noteSkin, 'countdown');
			if (fromSkin != null) {
				countData = fromSkin;
				var folder = NoteSkinLoader.imageFolder(noteSkin, 'countdown');
				imageFolder = StringTools.endsWith(folder, '/') ? folder.substr(0, folder.length - 1) : folder;
			}
		}

		if (countData == null)
			countData = FormatJson.readJson(Paths.json('game/ui/countdown/$countdownName/$countdownName'));

		if (countData == null || countData.countdown == null)
			return;

		for (step in countData.countdown) {
			if (step?.props?.path != null)
				queue.image('$imageFolder/${step.props.path}');
		}
	}

	public static function audio(queue:AssetQueue, song:SongConfig, songFolder:String):Void {
		Paths.currentSong = songFolder;

		queue.sound(Paths.songAudio('Inst' + (song.instPrefix ?? '')));
		if (!song.needVoices)
			return;

		if (song.vocs == null || song.vocs.length == 0) {
			queue.sound(Paths.songAudio('Voices' + (song.vocPrefix ?? '')));
			return;
		}

		for (i in 0...song.chars.length) {
			var stem = i < song.vocs.length ? song.vocs[i] : null;
			if (stem == null || stem == '')
				continue;
			var name = stem;
			var resolved = Paths.songAudio(name);
			while (resolved == null && name.lastIndexOf('-') > 0) {
				name = name.substr(0, name.lastIndexOf('-'));
				resolved = Paths.songAudio(name);
			}
			queue.sound(resolved);
		}
	}

	public static function stage(queue:AssetQueue, stageName:String):Void {
		var stageData:Null<StageData> = StageData.StageDataConfig.parseStageData(stageName);
		if (stageData == null || stageData.elements == null)
			return;

		for (el in stageData.elements) {
			if (el.props == null || el.props.path == null)
				continue;
			var folder = el.props.folder ?? 'game/stages/$stageName';
			queue.image(join(folder, el.props.path));
		}
	}

	public static function character(queue:AssetQueue, charName:String):Void {
		var charData:Null<CharacterData> = CharacterData.CharacterDataConfig.parseCharacterData(charName);
		if (charData == null)
			return;

		if (charData.render != null && charData.render.layers != null) {
			for (layer in charData.render.layers) {
				var folder = layer.folder ?? 'game/characters';

				if (layer.path != null)
					queue.image(join(folder, layer.path));

				if (layer.anims == null)
					continue;
				for (anim in layer.anims) {
					var fp = animFilePath(anim);
					if (fp != null && fp != layer.path)
						queue.image(join(folder, fp));
				}
			}
			queue.image('game/characters/$charName/$charName');
		}

		characterIcon(queue, charName, charData);
	}

	static function characterIcon(queue:AssetQueue, charName:String, charData:CharacterData):Void {
		var props = charData.icon?.props;
		if (props == null || props.path == null) {
			queue.image('game/characters/$charName/$charName', true);
			return;
		}

		var folder = props.folder ?? 'game/characters/$charName';
		queue.image(join(folder, props.path), true);

		if (props.anims == null)
			return;
		for (anim in props.anims) {
			var fp = animFilePath(anim);
			if (fp != null && fp != props.path)
				queue.image(join(folder, fp), true);
		}
	}

	public static function noteSkinAssets(queue:AssetQueue, skinName:String):Void {
		var noteSkinData:Null<NoteSkinData> = NoteSkinLoader.read(skinName, 'strumnotes');
		if (noteSkinData != null && noteSkinData.props != null && noteSkinData.props.path != null) {
			var folder = noteSkinData.props.folder;
			queue.image(folder != null && folder != '' ? '$folder/${noteSkinData.props.path}' : 'game/noteskins/$skinName/strumnotes/${noteSkinData.props.path}');
		}
	}

	static function animFilePath(anim:AnimData):Null<String> {
		if (anim.filePath == null)
			return null;
		return (anim.filePath is String) ? cast anim.filePath : (cast anim.filePath : Array<Dynamic>)[0];
	}
}
