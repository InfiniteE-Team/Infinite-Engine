package funkinIE.game.audio;

import core.audio.Sound;
import core.schema.data.song.SongConfig;
import funkinIE.game.controllers.CharacterController;

class VoicesPack {
	public var main:Sound;
	public var group:Array<Sound> = [];
	public var map:Map<String, Sound> = new Map();
	public var playerVocals:Array<Sound> = [];

	public function new() {}

	public function load(SONG:SongConfig, onRegister:(Sound) -> Void):Void {
		clear();
		if (SONG == null)
			return;

		if (SONG.absolutePath != null)
			loadFromAbsPath(SONG, onRegister);
		if (group.length == 0)
			loadSeparated(SONG, onRegister);

		if (group.length > 0)
			main = group[0];
	}

	function loadSeparated(SONG:SongConfig, onRegister:(Sound) -> Void):Void {
		var stems:Array<{id:String, file:String}> = [];
		var hasVocs = SONG.vocs != null && SONG.vocs.length > 0;

		if (hasVocs) {
			var used:Array<String> = [];
			for (i in 0...SONG.chars.length) {
				var file = resolveVoiceStem(i < SONG.vocs.length ? SONG.vocs[i] : '');
				if (file != null && file != '' && !used.contains(file)) {
					used.push(file);
					stems.push({id: SONG.chars[i].id, file: file});
				}
			}
		} else {
			var used:Array<String> = [];
			for (char in SONG.chars) {
				for (candidate in [char.name, char.id]) {
					if (candidate == null || candidate == '')
						continue;
					var file = 'Voices-' + candidate;
					if (Paths.getPath(file, 'songAudio') != null && !used.contains(file)) {
						used.push(file);
						stems.push({id: char.id, file: file});
						break;
					}
				}
			}
		}
		if (stems.length == 0)
			stems.push({id: 'default', file: 'Voices' + (SONG.vocPrefix ?? '')});

		for (s in stems) {
			var p = Paths.getPath(s.file, 'songAudio');
			if (p == null) {
				Console.log('Voices: not exist ${s.file}', true);
				continue;
			}
			var sound = new Sound(MUSIC, p);
			registerVocal(s.id, sound, SONG, onRegister);
		}
	}

	function loadFromAbsPath(SONG:SongConfig, onRegister:(Sound) -> Void):Void {
		var audioDir = SONG.absolutePath + '/audio';
		if (!Paths.exists(audioDir))
			return;

		var stems:Array<{id:String, path:String}> = [];
		for (char in SONG.chars) {
			for (candidate in [char.name, char.id]) {
				if (candidate == null || candidate == '')
					continue;
				var path = '$audioDir/Voices-$candidate.ogg';
				if (Paths.exists(path) && !Lambda.exists(stems, s -> s.path == path)) {
					stems.push({id: char.id, path: path});
					break;
				}
			}
		}

		if (stems.length == 0) {
			var path = '$audioDir/Voices' + (SONG.vocPrefix ?? '') + '.ogg';
			if (Paths.exists(path))
				stems.push({id: 'default', path: path});
		}

		for (s in stems) {
			if (!Paths.exists(s.path))
				continue;
			var sound = new Sound(MUSIC, s.path);
			sound.volume = 1.0;
			registerVocal(s.id, sound, SONG, onRegister);
		}
	}

	function registerVocal(id:String, sound:Sound, SONG:SongConfig, onRegister:(Sound) -> Void):Void {
		if (sound == null)
			return;

		group.push(sound);
		map.set(id, sound);
		if (onRegister != null)
			onRegister(sound);

		var charData = Lambda.find(SONG.chars, c -> c.id == id);
		if (charData != null && CharacterController.namesPlayer.contains(charData.role))
			playerVocals.push(sound);
	}

	function resolveVoiceStem(stem:String):String {
		var name = stem;
		while (Paths.getPath(name, 'songAudio') == null && name.lastIndexOf('-') > 0)
			name = name.substr(0, name.lastIndexOf('-'));
		return name;
	}

	public function updateVolume(SONG:SongConfig, isMiss:Bool, elapsed:Float):Void {
		if (group.length == 0)
			return;

		var isSplit = playerVocals.length > 0 && playerVocals.length < group.length;

		for (voice in group) {
			if (voice == null)
				continue;
			if (SONG.vocs == null || SONG.needVoices) {
				if (isMiss) {
					if (!isSplit || playerVocals.contains(voice))
						voice.volume = 0;
				} else if (voice.volume < 1) {
					voice.volume = Math.min(1, voice.volume + elapsed);
				}
			}
		}
	}

	public function muteOnMiss():Void {
		var toMute = playerVocals.length > 0 ? playerVocals : group;
		for (voice in toMute)
			if (voice != null)
				voice.volume = 0;
	}

	public function resync(targetTime:Float, ?threshold:Float = 40):Void {
		for (voice in group) {
			if (voice == null || voice.length <= 0)
				continue;
			if (targetTime >= voice.length)
				continue;

			if (!voice.exists)
				voice.exists = true;

			if (!voice.playing) {
				voice.play(true, targetTime);
				continue;
			}
			if (Math.abs(voice.time - targetTime) > threshold)
				voice.time = targetTime;
		}
	}

	public function setVolumeByName(charName:String, vol:Float):Void {
		if (map.exists(charName))
			map.get(charName).volume = vol;
	}

	public function setTime(time:Float):Void {
		for (v in group) {
			if (v != null)
				v.time = time;
		}
	}

	public function clear():Void {
		for (v in group) {
			if (v != null) {
				v.stop();
				v.destroy();
			}
		}
		main = null;
		group = [];
		playerVocals = [];
		map = new Map();
	}

	public function destroy():Void {
		clear();
		group = null;
		playerVocals = null;
		map = null;
	}
}
