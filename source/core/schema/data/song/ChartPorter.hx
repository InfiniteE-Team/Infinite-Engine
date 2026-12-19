package core.schema.data.song;

import modding.vslice.VSliceUtil;
import core.schema.data.song.ports.*;

class ChartPorter {
	static var converters:Array<FormatChartConverter> = [
		new PsychPorter(),
		new LegacyPorter(),
		new VSlicePorter(),
		new CNEPorter(),
		new NMVPorter()
	];

	public static function tryConvert(raw:Dynamic, ?diff:String, ?meta:Dynamic):Null<SongData> {
		if (raw.meta != null)
			return null;

		if (diff != null)
			Reflect.setField(raw, '_diff', diff);
		if (meta != null)
			VSliceUtil.applyMeta(raw, meta);

		for (converter in converters) {
			if (converter.detect(raw))
				return converter.convert(raw);
		}

		trace('Chart Format Unknown or Chart Native');
		return null;
	}

	public static function tryConvertOsu(osuPath:String):Null<SongData> {
		if (osuPath == null || !Paths.exists(osuPath))
			return null;

		return OsuPorter.readOsu(osuPath);
	}
}
