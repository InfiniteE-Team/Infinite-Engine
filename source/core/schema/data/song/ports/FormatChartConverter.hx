package core.schema.data.song.ports;

interface FormatChartConverter {
	public function detect(raw:Dynamic):Bool;
	public function convert(raw:Dynamic):SongData;
}
