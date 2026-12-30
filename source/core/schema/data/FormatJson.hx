package core.schema.data;

import haxe.io.Path;
import core.schema.data.JsonWatcher;
import jsonmod.Json as JsonMod;

class FormatJson {
	public static function readJson<T>(data:String, ?callback:Void->Void):Null<T> {
		if (data == null || !Paths.exists(data))
			return null;

		var content:Null<String> = Paths.readText(data);
		if (content == null)
			return null;

		#if HSCRIPT_ALLOWED
		if (core.ConfigMain.globalData.developerMode && callback != null)
			JsonWatcher.watch(data, callback);
		#end

		return cast JsonMod.parse(content);
	}

	public static function saveText(file:String, content:String):String {
		final path = core.assets.Library.writePath(file);
		final directory = Path.directory(path);
		if (!Paths.exists(directory))
			sys.FileSystem.createDirectory(directory);

		sys.io.File.saveContent(path, content);
		core.assets.Library.forget(file);

		return path;
	}

	public static function getIconDataPlaceholder(?customData:core.schema.data.game.objects.CharacterData.IconData):core.schema.data.game.objects.CharacterData.IconData {
		if (customData == null) {
			return {
				props: null,
				bumpInBeats: true,
				stepTempo: 2.0
			};
		}

		return {
			props: customData.props != null ? customData.props : null,
			bumpInBeats: customData.bumpInBeats != null ? customData.bumpInBeats : true,
			stepTempo: customData.stepTempo != null ? customData.stepTempo : 2.0,
			size: customData.size
		};
	}

	public static function getCharDataPlaceholder():core.schema.data.game.objects.CharacterData {
		return {
			meta: {
				isPlayer: true
			},
			gameplay: {
				position: [0, 0],
				cameraOffset: [170, -140],
				death: {
					character: "bf-death",
					sound: "default/fnf_loss_sfx",
					music: "default/gameOver",
					endSound: "default/gameOverEnd"
				},
				idleAfterSing: true
			},
			render: {
				layers: [
					{
						name: "Undefined Character",
						path: "infinite/Infinite",
						position: [0, 0],
						scale: [1, 1],
						alpha: 1.0,
						visible: true,
						flipX: false,
						flipY: false,
						antialiasing: true,
						anims: [
							{
								name: "idle",
								prefix: "infinite_idle",
								offsets: [0, 0],
								framerate: 24,
								looped: false
							},
							{
								name: "singLEFT",
								prefix: "infinite_left",
								offsets: [7, -3],
								framerate: 12,
								looped: false
							},
							{
								name: "singRIGHT",
								prefix: "infinite_right",
								offsets: [-6, -2],
								framerate: 12,
								looped: false
							},
							{
								name: "singUP",
								prefix: "infinite_up",
								offsets: [0, 0],
								framerate: 12,
								looped: false
							},
							{
								name: "singDOWN",
								prefix: "infinite_down",
								offsets: [-6, -1],
								framerate: 12,
								looped: false
							}
						]
					}
				]
			},
			icon: {
				props: {
					name: "bf-icon",
					path: "bf",
					flipX: false,
					frameScale: [150, 150],
					firstAnim: "normal",
					anims: [
						{
							name: "losing",
							indices: [1],
							offsets: [0, 0],
							framerate: 24,
							looped: false
						},
						{
							name: "normal",
							indices: [0],
							offsets: [0, 0],
							framerate: 24,
							looped: false
						}
					]
				},
				bumpInBeats: true,
				stepTempo: 2
			}
		};
	}
}
