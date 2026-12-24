package core.schema.data.song;

import core.assets.Library;
import modding.vslice.format.VSliceFormat;
import modding.vslice.VSliceUtil;

class SongConfig {
	public var songData:SongData;

	public var songName:String = 'Fresh';
	public var bpmSong:Float = 120;
	public var speed:Float = 1.2;
	public var needVoices:Bool = true;
	public var stage:String = 'stage';
	public var countdown:String = 'default';

	public var chars:Array<SongData.CharDataJson> = [];

	public var noteLane:Int = 0;
	public var noteSkin:String = 'default';
	public var noteTime:Float = 0;

	public var strumsVisible:Bool = true;

	public var instPrefix:String = '';
	public var vocPrefix:String = '';
	public var vocs:Array<String> = [];

	public var lbase:Float = 0.0;

	public var absolutePath:String = null;

	public function new() {}

	public function configSong(songFolder:String, diff:String) {
		var osuPath:String = null;
		var baseFile = 'game/songs/$songFolder/charts/$diff';
		var candidate = Library.findLib('$baseFile.osu');
		if (Paths.exists(candidate))
			osuPath = candidate;

		var nativeMeta:Bool = false;
		var nativeChart:Bool = false;

		if (osuPath != null) {
			songData = ChartPorter.tryConvertOsu(osuPath);
			Console.log('SongData: load Song path: $osuPath');
		}

		if (songData == null) {
			var raw:Dynamic = FormatJson.readJson(Paths.json(baseFile));
			var meta:Dynamic = null;

			if (raw == null && VSliceUtil.active() != null) {
				raw = VSliceUtil.active().chart(songFolder);
				meta = VSliceUtil.active().metadata(songFolder);
			}
			if (raw == null)
				return;

			if (meta == null)
				meta = VSliceUtil.baseMetadata(songFolder, diff);

			nativeMeta = raw.meta != null;
			nativeChart = raw.gameplay != null;
			var converted = ChartPorter.tryConvert(raw, diff, meta);
			songData = converted ?? cast raw;

			if (raw.lbase != null) {
				lbase = cast raw.lbase;
				SongData.NoteDataUtil.normalize(songData.notes, lbase);
			}

			Console.log('SongData: load Song path: $baseFile');
		}

		if (songData == null)
			return;

		applyExternalMeta(rel -> Library.findLib('game/songs/$songFolder/$rel'), diff, nativeMeta);
		loadSeparateEvents(rel -> Library.findLib('game/songs/$songFolder/$rel'), diff, nativeChart);

		songName = songData.meta.song ?? 'Fresh';
		bpmSong = songData.meta.bpm ?? 120;
		speed = songData.meta.speed ?? 1.2;
		needVoices = songData.meta.needVoices ?? true;
		stage = songData.meta.stage ?? 'stage';
		countdown = songData.meta.countdown ?? 'default';
		instPrefix = songData.meta.instPrefix ?? '';
		vocPrefix = songData.meta.vocPrefix ?? '';
		vocs = songData.meta.vocs ?? [];

		for (note in songData.notes) {
			noteLane = note.lane ?? 0;
			noteTime = note.time ?? 0;
		}

		RhythmCore.changeBPM(bpmSong);

		chars = songData.gameplay.chars;

		for (i in 0...chars.length) {
			noteSkin = chars[i].strums.noteSkin ?? 'default';
			strumsVisible = chars[i].strums.visible ?? true;
		}
	}

	public static function getSongName(songFolder:String, ?diff:String):String {
		var resolve = (rel:String) -> Library.findLib('game/songs/$songFolder/$rel');

		var layers:Array<Dynamic> = [];
		if (diff != null) {
			layers.push(FormatJson.readJson(resolve('charts/$diff.json'))?.meta);
			layers.push(FormatJson.readJson(resolve('meta/$diff.json')));
		}
		layers.push(FormatJson.readJson(resolve('meta.json')));

		for (layer in layers) {
			var name:Null<String> = layer?.displayName ?? layer?.song;
			if (name != null)
				return name;
		}

		if (VSliceUtil.active() != null) {
			var meta:Dynamic = VSliceUtil.active().metadata(songFolder);
			if (meta?.songName != null)
				return meta.songName;
		}

		var chartsPath = Library.findLib('game/songs/$songFolder/charts');
		if (chartsPath != null) {
			for (file in sys.FileSystem.readDirectory(chartsPath)) {
				if (StringTools.endsWith(file, '.json')) {
					var raw:Dynamic = FormatJson.readJson('$chartsPath/$file');
					if (raw?.meta?.song != null)
						return raw.meta.song;
					break;
				}
			}
		}

		return songFolder;
	}

	public function configSongFromAbsPath(folderPath:String, diff:String):Void {
		var chartsPath = '$folderPath/charts';
		var chartPath = '$chartsPath/$diff.json';

		var nativeMeta:Bool = false;
		var nativeChart:Bool = false;

		var osuPath = '$chartsPath/$diff.osu';
		if (Paths.exists(osuPath))
			songData = ChartPorter.tryConvertOsu(osuPath);

		if (songData == null) {
			if (!Paths.exists(chartPath))
				return;
			var raw:Dynamic = FormatJson.readJson(chartPath);
			if (raw == null)
				return;

			nativeMeta = raw.meta != null;
			nativeChart = raw.gameplay != null;
			var converted = ChartPorter.tryConvert(raw, diff, null);
			songData = converted ?? cast raw;
		}

		if (songData == null)
			return;

		applyExternalMeta(rel -> '$folderPath/$rel', diff, nativeMeta);

		loadSeparateEvents(rel -> '$folderPath/$rel', diff, nativeChart);

		songName = songData.meta.song ?? 'Fresh';
		bpmSong = songData.meta.bpm ?? 120;
		speed = songData.meta.speed ?? 1.2;
		needVoices = songData.meta.needVoices ?? true;
		stage = songData.meta.stage ?? 'stage';
		countdown = songData.meta.countdown ?? 'default';
		instPrefix = songData.meta.instPrefix ?? '';
		vocPrefix = songData.meta.vocPrefix ?? '';
		vocs = songData.meta.vocs ?? null;

		RhythmCore.changeBPM(bpmSong);
		chars = songData.gameplay.chars;
		for (i in 0...chars.length) {
			noteSkin = chars[i].strums.noteSkin ?? 'default';
			strumsVisible = chars[i].strums.visible ?? true;
		}
		this.absolutePath = folderPath;
	}

	private function loadSeparateEvents(resolve:String->Null<String>, diff:String, nativeChart:Bool):Void {
		if (nativeChart && songData.gameplay != null) {
			var own = songData.gameplay.events;
			if (songData.gameplay.ownEvents == true || (own != null && own.length > 0))
				return;
		}

		var path = resolve('events/$diff.json');
		if (path == null || !Paths.exists(path))
			path = resolve('events.json');

		var raw:Dynamic = FormatJson.readJson(path);
		if (raw == null)
			return;

		var list:Dynamic = null;

		if (Std.isOfType(raw, Array))
			list = raw;
		else if (Reflect.field(raw, 'events') != null)
			list = Reflect.field(raw, 'events');
		else if (Reflect.field(raw, 'song') != null) {
			var songObj:Dynamic = Reflect.field(raw, 'song');
			var psychEvents:Dynamic = Reflect.field(songObj, 'events');
			if (psychEvents != null && Std.isOfType(psychEvents, Array))
				list = core.schema.data.song.ports.NMVPorter.convertPsychEvents(cast psychEvents);
		}

		if (list == null || !Std.isOfType(list, Array))
			return;

		if (songData.gameplay == null)
			songData.gameplay = cast {chars: [], events: []};
		songData.gameplay.events = cast list;
		Console.log('SongData: events loaded from $path');
	}

	private function applyExternalMeta(resolve:String->Null<String>, diff:String, nativeMeta:Bool):Void {
		var external:Dynamic = {};
		mergeMeta(external, FormatJson.readJson(resolve('meta.json')));
		mergeMeta(external, FormatJson.readJson(resolve('meta/$diff.json')));

		var result:Dynamic = {};
		mergeMeta(result, nativeMeta ? external : songData.meta);
		mergeMeta(result, nativeMeta ? songData.meta : external);
		songData.meta = cast result;
	}

	private static function mergeMeta(target:Dynamic, source:Dynamic):Void {
		if (source == null)
			return;

		for (key in Reflect.fields(source)) {
			var value:Dynamic = Reflect.field(source, key);
			if (value != null)
				Reflect.setField(target, key, value);
		}
	}
}
