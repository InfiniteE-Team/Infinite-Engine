package core.schema.data.game.objects;

import core.assets.Library;
#if V_SLICE_SUPPORT
import modding.vslice.VSliceStages;
import modding.vslice.VSlicePaths;
#end
import core.schema.data.extensions.AudioData;
import core.schema.data.extensions.SpriteData.ObjectData;
import core.schema.enums.ElementType;

typedef StageData = {
	var name:String;
	var defaultZoom:Float;
	var elements:Array<StageElement>;
	var ?hideGF:Bool;
}

typedef StageElement = {
	var type:ElementType;
	var ?props:ObjectData;
	var ?audio:AudioData;
	var ?repeatX:Bool;
	var ?repeatY:Bool;
	var ?velocityX:Float;
	var ?velocityY:Float;

	// chars
	var ?id:String;
	var ?position:Array<Float>;
	var ?camPos:Array<Float>;
	var ?anchorFeet:Bool;
	var ?alpha:Float;
	var ?zIndex:Int;
}

class StageDataConfig {
	/**
	 * Load a stage's JSON file and parse its data.
	 *
	 * @param stageId The stage to load.
	 * @return The stage data, or a valid fallback if validation failed.
	 */
	public static function parseStageData(stageId:String):Null<StageData> {
		final newPath = haxe.io.Path.withoutExtension(VSlicePaths.rel('stageNew', ['id' => stageId]));
		final basePath = haxe.io.Path.withoutExtension(VSlicePaths.rel('stageBase', ['id' => stageId]));
		final oldPath = haxe.io.Path.withoutExtension(VSlicePaths.rel('stage', ['id' => stageId]));

		final path = if (Paths.exists(Library.findLib('$newPath.json'))) newPath; else if (Paths.exists(Library.findLib('$basePath.json'))) basePath; else
			oldPath;

		var stageData:Null<StageData> = VSliceStages.readStage(Paths.getPath(path, JSON));

		if (stageData == null || stageData.elements == null) {
			Console.log('Stage: WARNING: "$stageId" is not a stage format the engine reads, using stage', true);
			stageData = FormatJson.readJson('${Library.baseFolder}/game/stages/stage/stage.json');
		}

		return stageData;
	}
}
