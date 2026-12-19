import core.system.EngineData;
import funkinIE.menus.options.OptionsMenuSubstate;
import flixel.text.FlxTextBorderStyle;

class MainMenuState extends ScriptState {
	var options:Array<FlxSprite> = [];
	var menuOptions:Array<String> = ['storymode', 'freeplay', 'credits', 'options'];
	var curSelected:Int = 0;

	var acceptOption:Bool = false;

	public function new()
		super();

	override public function create() {
		super.create();

		MasterAudio.playMusic(Paths.getPath('menus/freakyMenu/freakyMenu', 'music'), 0.6, 102, true);

		#if DISCORD_ALLOWED
		core.api.DiscordAPI.instance.setPresence({
			state: "In the Menu",
			details: "Infinite Engine",
			largeImageKey: "icon"
		});
		#end

		final bg:FlxSprite = new FlxSprite();
		bg.loadGraphic(Paths.getPath('menus/menuBG', 'image'));
		bg.antialiasing = SaveData.data.antialiasing;
		bg.scale.set(1.125, 1.125);

		final bgScrollDivisor:Float = menuOptions.length > 0 ? menuOptions.length : 1;
		bg.scrollFactor.y *= (0.5 / bgScrollDivisor);

		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		for (i in 0...menuOptions.length) {
			var option:FlxSprite = new FlxSprite(0, 100 + (i * 170));
			option.frames = Paths.getPath('menus/mainmenu/' + menuOptions[i], 'animated');
			option.animation.addByPrefix('idle', menuOptions[i] + ' idle', 24, true);
			option.animation.addByPrefix('selected', menuOptions[i] + ' selected', 24, true);
			option.antialiasing = SaveData.data.antialiasing;
			option.ID = i;
			option.animation.play('idle');
			option.x = (FlxG.width - option.width) / 2; // centre
			option.updateHitbox();
			options.push(option);
			add(option);
		}

		var game:FlxText = new FlxText(FlxG.width * 0.01, FlxG.height * 0.95, FlxG.width, 'Infinite Engine v' + EngineData.version);
		game.setFormat(Paths.getPath('Funkin.otf', 'font'), 24, 0xFFFFFFFF, "left");
		game.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
		game.antialiasing = SaveData.data.antialiasing;
		game.scrollFactor.set(0, 0);
		add(game);

		var modsText:FlxText = new FlxText(FlxG.width * 0.01, FlxG.height * 0.91, FlxG.width, 'Press Tab - Mods Menu');
		modsText.setFormat(Paths.getPath('Funkin.otf', 'font'), 24, 0xFFFFFFFF, "left");
		modsText.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2, 1);
		modsText.antialiasing = SaveData.data.antialiasing;
		modsText.scrollFactor.set(0, 0);
		add(modsText);

		change(0);
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		var denom:Float = options.length > 1 ? (options.length - 1) : 1;
		var progress:Float = options.length > 1 ? (curSelected / denom) : 0.5;
		var anchorRatio:Float = 0.1 + 0.5 * progress;
		var targetScrollY:Float = curSelected * 200 - FlxG.height * anchorRatio;
		var lerpFactor:Float = FlxMath.bound(1 - Math.pow(1 - 0.25, elapsed * 60), 0, 1);
		FlxG.camera.scroll.y = FlxMath.lerp(FlxG.camera.scroll.y, targetScrollY, lerpFactor);

		if (acceptOption)
			return;

		var upP = Controls.UI_UP;
		var downP = Controls.UI_DOWN;
		var accept = Controls.ACCEPT;

		if (downP)
			change(1);
		if (upP)
			change(-1);

		#if mobile
		for (i in 0...options.length) {
			if (TouchUtil.justPressed(options[i])) {
				if (curSelected == i) {
					accept = true;
				} else {
					change(i - curSelected);
				}
			}
		}
		#end

		if (FlxG.keys.justPressed.TAB)
			MusicBeatState.switchState(() -> new funkinIE.menus.ModsState());

		if (FlxG.keys.justPressed.SEVEN)
			MusicBeatState.switchState(() -> new modding.editors.DebugMenu());

		if (accept) {
			MasterAudio.playSFX(Paths.getPath('menus/confirmMenu', 'sound'));
			if (SaveData.data.flashingLights)
				FlxG.camera.flash(0xFFFFFFFF, 0.4);
			acceptOption = true;
			new FlxTimer().start(1, function() {
				switch (menuOptions[curSelected]) {
					case 'storymode':
						MusicBeatState.switchState(() -> new funkinIE.menus.StoryMenuState());
					case 'freeplay':
						MusicBeatState.switchState(() -> new funkinIE.menus.FreeplayState());
					case 'credits':
						MusicBeatState.switchState(() -> new funkinIE.menus.CreditsState());
					case 'options':
						openSubState(new OptionsMenuSubstate([FlxG.camera]));
						acceptOption = false;
				}
			});
		}

		if (Controls.BACK) {
			acceptOption = true;
			ScriptClass.switchState('TitleState');
		}
	}

	public function change(changeAmount:Int = 0):Void {
		curSelected += changeAmount;

		if (curSelected < 0)
			curSelected = menuOptions.length - 1;
		if (curSelected >= menuOptions.length)
			curSelected = 0;

		if (changeAmount != 0)
			MasterAudio.playSFX(Paths.getPath('menus/scrollMenu', 'sound'));

		for (i in 0...options.length) {
			var item:FlxSprite = options[i];

			item.animation.play(i == curSelected ? 'selected' : 'idle');

			item.x = (FlxG.width - item.width) / 2;

			item.centerOffsets();
		}
	}
}
