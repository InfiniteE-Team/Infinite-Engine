package funkinIE.transitions.loading;

import funkinIE.game.PlayState;
import core.assets.loading.AssetQueue;
import core.assets.loading.SongAssets;
import core.schema.interfaces.HotReloading;
import funkinIE.menus.objects.FunkinLoadingCharacter;
import core.schema.data.menus.loading.LoadingCharacterData;

class LoadingState extends MusicBeatState {
	public var onQueueCollect:Null<LoadingState->Void>;

	public var onStateReady:Null<() -> MusicBeatState>;

	var total:Int = 0;
	var loaded:Int = 0;
	var done:Bool = false;

	// what this state loads, filled by "onQueueCollect" (in "SongAssets") or by scripts through "enqueue"
	public var assets:AssetQueue = new AssetQueue();

	// kept so scripts that used "queue" / "audioQueue still work
	public var queue(get, never):Array<String>;
	public var audioQueue(get, never):Array<String>;

	inline function get_queue():Array<String>
		return assets.images;

	inline function get_audioQueue():Array<String>
		return assets.audio;

	public static final BAR_PAD:Int = 16;

	public var barTargetX:Float = 0;

	var barStartX:Float = 0;

	// loading more at once spikes the RAM -JloorDev
	static inline final MAX_LOADING:Int = 2;

	var loading:Int = 0;
	var nextImage:Int = 0;
	var nextAudio:Int = 0;
	var destroyed:Bool = false;

	var bar:Null<core.graphics.sprites.FunkinSprite> = null;
	var micStand:Null<core.graphics.sprites.FunkinSprite> = null;
	var character:Null<FunkinLoadingCharacter> = null;

	var dataList:Array<LoadingCharacterData> = [];

	var prebuiltState:Null<MusicBeatState> = null;

	var prebuiltInterface:Null<HotReloading> = null;
	var isPrebuiltDone:Bool = false;

	public function new(?onQueue:LoadingState->Void, ?onReady:() -> MusicBeatState) {
		super();
		this.onQueueCollect = onQueue;
		this.onStateReady = onReady;

		bar = new core.graphics.sprites.FunkinSprite(0, 0, true);
		micStand = new core.graphics.sprites.FunkinSprite(0, 0, true);
		character = new FunkinLoadingCharacter();
	}

	public static function forSong(songFolder:String, curDifficulty:Int = 0):LoadingState {
		return new LoadingState((ls) -> SongAssets.collectSong(ls.assets, songFolder, curDifficulty), () -> new PlayState(songFolder, curDifficulty));
	}

	override public function create() {
		super.create();

		if (FlxG.mouse != null)
			FlxG.mouse.visible = false;

		#if HSCRIPT_ALLOWED
		initScript();
		script.executeAll();
		script.call("onCreate", []);
		#end

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		buildLoadingUI();

		if (onStateReady != null) {
			prebuiltState = onStateReady();
			try {
				prebuiltInterface = cast(prebuiltState, HotReloading);
			} catch (_:Dynamic) {
				prebuiltInterface = null;
			}
		}

		if (onQueueCollect != null)
			onQueueCollect(this);

		total = assets.images.length + assets.audio.length;

		if (total == 0 && isPrebuiltReady())
			onAllLoaded();
	}

	function buildLoadingUI() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onCreateCancel", []))
			return;
		#end

		loadCharacterData();
		getCharacter();

		micStand.loadGraphic(Paths.image('menus/loading/mic-stand'));
		micStand.scale.set(0.24, 0.24);
		micStand.updateHitbox();
		micStand.x = FlxG.width - (micStand.width + 45);
		micStand.y = FlxG.height - (micStand.height + 30);
		add(micStand);

		barTargetX = barStartX = micStand.x;

		bar.alpha = 0.9;
		bar.makeSolidColor(Std.int(micStand.width) + BAR_PAD, Std.int(micStand.height) + BAR_PAD, flixel.util.FlxColor.BLACK);
		bar.setPosition(barTargetX, micStand.y);
		add(bar);

		#if HSCRIPT_ALLOWED
		script.call("postCreate", []);
		#end
	}

	final charNames:Array<String> = [];

	function loadCharacterData():Void {
		final folder = core.assets.Library.findLib('menus/loading/characters');
		if (folder == null || !Paths.exists(folder) || !sys.FileSystem.isDirectory(folder))
			return;

		for (file in sys.FileSystem.readDirectory(folder)) {
			final fullPath = '$folder/$file';
			if (!sys.FileSystem.isDirectory(fullPath))
				continue;
			var data:LoadingCharacterData = FormatJson.readJson('$fullPath/$file.json');
			if (data != null) {
				dataList.push(data);
				charNames.push(file);
			}
		}
	}

	public function getCharacter():Void {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onGetCharacterCancel", []))
			return;
		#end

		if (charNames.length == 0)
			return;

		var weights:Array<Float> = [];
		for (data in dataList)
			weights.push(data.weight);

		var characterData:LoadingCharacterData = FlxG.random.getObject(dataList, weights);
		var idx:Int = dataList.indexOf(characterData);
		var characterId:String = charNames[idx];
		character.loadCharacter(characterData, Paths.animated('menus/loading/characters/$characterId/$characterId'));
		add(character);

		#if HSCRIPT_ALLOWED
		script.call("postGetCharacter", []);
		#end
	}

	public inline function enqueue(path:String, keep:Bool = false)
		assets.image(path, keep);

	public inline function enqueueAudio(path:String)
		assets.sound(path);

	function loadNext() {
		while (loading < MAX_LOADING && (nextImage < assets.images.length || nextAudio < assets.audio.length)) {
			loading++;
			if (nextImage < assets.images.length) {
				var path = assets.images[nextImage++];
				core.system.Memory.cacheAutoAsync(path, _ -> onAssetLoaded(), assets.shouldKeep(path));
			} else
				loadAudio(assets.audio[nextAudio++]);
		}
	}

	function loadAudio(absPath:String) {
		core.system.Memory.hookPump();
		sys.thread.Thread.create(function() {
			var oflSound:openfl.media.Sound = null;
			try {
				var buffer = lime.media.AudioBuffer.fromFile(absPath);
				oflSound = buffer != null ? openfl.media.Sound.fromAudioBuffer(buffer) : null;
			} catch (e:Dynamic) {
				Console.log('LoadingState: could not load "$absPath": $e', true);
			}
			core.system.Memory.post(function() {
				if (oflSound != null && !core.audio.Sound.streamedCache.exists(absPath))
					core.audio.Sound.streamedCache.set(absPath, oflSound);
				onAssetLoaded();
			});
		});
	}

	function onAssetLoaded() {
		loading--;
		loaded++;
		if (!destroyed)
			updateBar();
	}

	function updateBar() {
		var progress:Float = flixel.math.FlxMath.bound(loaded / Math.max(1, total), 0, 1);
		barTargetX = barStartX + bar.width * progress;
	}

	inline function isPrebuiltReady():Bool {
		return prebuiltInterface == null || prebuiltInterface.prebuilt;
	}

	function onAllLoaded() {
		if (done)
			return;
		done = true;

		#if HSCRIPT_ALLOWED
		script.call("onAllLoaded", []);
		#end

		launchState();
	}

	function launchState() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onLaunch", []))
			return;
		#end

		if (prebuiltState != null)
			FlxG.switchState(() -> prebuiltState)
		else if (onStateReady != null)
			FlxG.switchState(onStateReady);
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);
		loadNext();

		#if HSCRIPT_ALLOWED
		if (script.callCancellable("onUpdateCancel", [elapsed]))
			return;
		#end

		if (prebuiltInterface != null && !prebuiltInterface.prebuilt)
			prebuiltInterface.prebuildStep();

		var assetsReady:Bool = (loaded >= total);

		if (assetsReady && isPrebuiltReady() && !done)
			onAllLoaded();

		bar.x = InfiniteUtil.smoothLerpPrecision(bar.x, barTargetX, elapsed, 0.2);

		#if HSCRIPT_ALLOWED
		if (script.hasScripts)
			script.call("postUpdate", [elapsed]);
		#end
	}

	override public function destroy() {
		destroyed = true;
		super.destroy();
		character = null;
		micStand = null;
		prebuiltInterface = null;
	}
}
