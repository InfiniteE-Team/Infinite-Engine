package core.rhythm;

class DiffsUtils {
	public static var difficulties:Array<String> = [];

	public static var diffCurrent:String = '';

	public static var defaultOrder:Array<String> = ["easy", "normal", "hard", "erect", "nightmare"];

	public function new() {}

	public static function getDifficulty(songFolder:String) {
		difficulties = [];
		var diffsDir = core.assets.Library.findLib('game/songs/$songFolder/charts/');

		if (diffsDir != null && Paths.exists(diffsDir)) {
			for (file in sys.FileSystem.readDirectory(diffsDir)) {
				var diffName = file.replace('.json', '').replace('.osu', '');
				if (!difficulties.contains(diffName))
					difficulties.push(diffName);
			}
		}

		#if V_SLICE_SUPPORT
		var format = modding.vslice.VSliceUtil.active();
		if (difficulties.length == 0 && format != null)
			difficulties = format.difficulties(songFolder);
		#end

		difficulties.sort(function(a:String, b:String):Int {
			var iA = defaultOrder.indexOf(a.toLowerCase());
			var iB = defaultOrder.indexOf(b.toLowerCase());

			if (iA == -1)
				iA = 999;
			if (iB == -1)
				iB = 999;

			return iA - iB;
		});

		if (diffCurrent == '' || !difficulties.contains(diffCurrent))
			diffCurrent = difficulties[0];
	}

	public static function getDiffIndex(diff:String):Int
		return difficulties.indexOf(diff);
}
