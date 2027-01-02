package core.schema.data.song.ports;

class CNEPorter implements FormatChartConverter {
	public function new() {}

	public function detect(raw:Dynamic):Bool {
		return raw.codenameChart == true || raw.chartVersion != null;
	}

	public function convert(raw:Dynamic):SongData {
		var strumLines:Array<Dynamic> = cast raw.strumLines ?? [];
		var events:Array<Dynamic> = cast raw.events ?? [];

		var meta:SongData.MetaData = {
			song: raw._songName ?? 'Unknown',
			bpm: raw._bpm ?? 160.0,
			speed: raw.scrollSpeed ?? 1.0,
			stage: raw.stage,
			needVoices: raw._needVoices ?? true
		};

		var chars:Array<SongData.CharDataJson> = [];
		for (sl in strumLines) {
			var charList:Array<Dynamic> = cast sl.characters ?? [];
			var id:String = charList.length > 0 ? cast charList[0] : 'bf';

			var role:String = switch (Std.string(sl.position)) {
				case 'dad' | 'opponent': 'dad';
				case 'girlfriend' | 'gf': 'girlfriend';
				default: 'boyfriend';
			};

			var basePos:Array<Float> = switch (role) {
				case 'dad': [50, -50];
				case 'boyfriend': [720, -50];
				default: [0, -50];
			};

			var offset:Array<Dynamic> = cast sl.strumPos ?? [0, 0];
			var strum:SongData.StrumsData = {
				visible: sl.visible ?? true,
				noteSkin: 'default',
				position: [basePos[0] + (offset[0] : Float), basePos[1] + (offset[1] : Float)],
				scale: sl.strumScale != null ? [sl.strumScale, sl.strumScale] : null,
				notesVisible: sl.type != 2
			};

			chars.push({
				id: id,
				role: role,
				strums: strum
			});
		}

		var notes:Array<core.schema.data.song.SongNote> = [];
		for (sl in strumLines) {
			if (sl.type == 2)
				continue;
			var charList:Array<Dynamic> = cast sl.characters ?? [];
			var charId:String = charList.length > 0 ? cast charList[0] : 'bf';

			var slNotes:Array<Dynamic> = cast sl.notes ?? [];
			for (n in slNotes) {
				notes.push({
					c: charId,
					l: cast n.id,
					t: cast n.time,
					d: n.sLen != null ? Math.round(n.sLen) : 0,
					type: n.type != null && n.type != 0 ? Std.string(n.type) : 'normal'
				});
			}
		}

		var convertedEvents:Array<SongData.EventsData> = [];
		for (e in events) {
			var params:Dynamic = e.params ?? [];
			convertedEvents.push({
				name: cast e.name,
				time: cast e.time,
				arguments: params
			});
		}

		return {
			lbase: 1,
			meta: meta,
			gameplay: {chars: chars, events: convertedEvents},
			notes: notes
		};
	}
}
