package modding.vslice;

import core.assets.Library;
import core.schema.data.game.objects.NoteSkinData;
import core.schema.data.extensions.SpriteData.AnimData;
import modding.vslice.VSlice.*;

class VSliceNoteStyles {
	public static inline final PREFIX:String = 'vslice-';

	static final DIRS = ['left', 'down', 'up', 'right'];

	public static function skinFor(noteStyle:String):Null<String> {
		if (noteStyle == null || noteStyle == '' || noteStyle == 'funkin')
			return null;
		return readMod(VSlicePaths.rel('notestyle', ['id' => noteStyle])) ?? readMod(VSlicePaths.rel('notestyleNew', ['id' => noteStyle])) != null ? PREFIX
			+ noteStyle : null;
	}

	public static function list():Array<String>
		return VSlice.isActive() ? [
			for (file in sortedJson(VSlicePaths.rel('notestylesDir')) ?? sortedJson(VSlicePaths.rel('notestylesDirNew')))
				PREFIX + file.substr(0, file.length - 5)
		] : [];

	public static function convert(styleId:String, part:String):Dynamic {
		var style:Dynamic = readMod(VSlicePaths.rel('notestyle', ['id' => styleId]));
		var assets:Dynamic = style?.assets;
		if (assets == null)
			return null;
		return switch (part) {
			case 'strumnotes':
				strumnotes(assets);
			case 'splashes':
				splashes(assets.noteSplash);
			case 'holdsplashes':
				holdsplashes(assets.holdNoteCover);
			case 'popups':
				popups(assets);
			case 'countdown':
				countdown(assets);
			default: null;
		};
	}

	static function prefixOf(data:Dynamic, key:String):String
		return Reflect.field(data, key)?.prefix;

	static function strumnotes(assets:Dynamic):NoteSkinData {
		var note:Dynamic = assets.note;
		var strum:Dynamic = assets.noteStrumline;
		var hold:Dynamic = assets.holdNote;
		var strumPath = stripLibrary(strum.assetPath);
		var notePath = stripLibrary(note.assetPath);
		var holdPath = hold?.assetPath != null ? stripLibrary(hold.assetPath) : null;
		var scale:Float = strum.scale ?? note.scale ?? 0.7;

		var holdSize = holdPath != null ? pngSize(Library.findLib('images/$holdPath.png')) : null;
		var holdFrame = holdSize != null ? [Std.int(holdSize[0] / 8), holdSize[1]] : null;

		var anims:Array<AnimData> = [];
		var add = (name:String, offsets:Array<Float>, ?prefix:String, ?file:String, ?frame:Int) -> anims.push({
			name: name,
			prefix: prefix,
			filePath: file,
			indices: frame != null ? [frame] : null,
			frameScale: frame != null ? holdFrame : null,
			framerate: 24,
			offsets: offsets
		});
		for (i in 0...4) {
			var dir = DIRS[i];
			add('note$i-Scroll', [0, 5], prefixOf(note.data, dir) + '0', notePath);
			if (holdFrame != null) {
				add('note$i-Hold', [0, 0], null, holdPath, i * 2);
				add('note$i-HoldEnd', [0, -2], null, holdPath, i * 2 + 1);
			}
			add('static$i', [-28, -30], prefixOf(strum.data, '${dir}Static'));
			add('press$i', [0, 0], prefixOf(strum.data, '${dir}Press'));
			add('confirm$i', [-28, -30], prefixOf(strum.data, '${dir}Confirm'));
		}

		return {
			description: 'V-Slice notestyle',
			props: {
				name: 'StrumNotes',
				path: strumPath,
				folder: '',
				scale: [scale, scale],
				antialiasing: assets.note?.isPixel != true,
				anims: anims
			}
		};
	}

	static function splashes(splash:Dynamic):Dynamic {
		// a style can turn them off and null would bring back the default skin - JloorDev
		if (splash?.data?.enabled == false)
			return {enabled: false};
		if (splash?.assetPath == null)
			return funkinIE.game.objects.sprites.notes.NoteSkins.read('default', 'splashes');
		var path = stripLibrary(splash.assetPath);
		var size = frameSize(path, null) ?? [260, 298];
		var extra:Dynamic = splash.offsets;
		var off = [
			-60 - (size[0] - 260) / 2 + num(extra, 0),
			-60 - (size[1] - 298) / 2 + num(extra, 1)
		];
		var anims:Array<AnimData> = [];
		for (i in 0...4) {
			var list:Array<Dynamic> = Reflect.field(splash.data, '${DIRS[i]}Splashes') ?? [];
			for (n in 0...2) {
				var entry:Dynamic = list.length > 0 ? list[n % list.length] : null;
				if (entry != null)
					anims.push({
						name: 'note$i-Splash$n',
						prefix: entry.prefix,
						framerate: entry.framerate ?? 24,
						looped: false,
						offsets: off
					});
			}
		}
		return {
			props: {
				name: 'Splash',
				path: path,
				folder: '',
				scale: [splash.scale ?? 1.0, splash.scale ?? 1.0],
				alpha: splash.alpha ?? 1.0,
				antialiasing: true,
				anims: anims
			}
		};
	}

	static function holdsplashes(cover:Dynamic):Dynamic {
		var data:Dynamic = cover?.data;
		if (data?.enabled == false)
			return {enabled: false};
		if (data == null)
			return funkinIE.game.objects.sprites.notes.NoteSkins.read('default', 'holdsplashes');
		var extra:Dynamic = cover.offsets;
		var anims:Array<AnimData> = [];
		var firstPath:String = null;
		for (i in 0...4) {
			var d:Dynamic = Reflect.field(data, DIRS[i]);
			if (d == null)
				continue;
			var path = stripLibrary(d.assetPath ?? cover.assetPath);
			firstPath ??= path;
			for (stage in [
				{key: 'start', anim: 'startHold', loop: false},
				{key: 'hold', anim: 'loopHold', loop: true},
				{key: 'end', anim: 'endHold', loop: false}
			]) {
				var prefix:String = Reflect.field(d, stage.key)?.prefix;
				if (prefix == null)
					continue;
				var size = frameSize(path, prefix) ?? [161, 125];
				var off = [85.5 - size[0] / 2 + num(extra, 0), 72.5 - size[1] / 2 + num(extra, 1)];
				anims.push({
					name: 'note$i-${stage.anim}',
					filePath: path,
					prefix: prefix,
					framerate: 24,
					looped: stage.loop,
					offsets: off
				});
			}
		}
		if (firstPath == null)
			return funkinIE.game.objects.sprites.notes.NoteSkins.read('default', 'holdsplashes');
		return {
			props: {
				name: 'HoldSplash',
				path: firstPath,
				folder: '',
				scale: [1.0, 1.0],
				antialiasing: true,
				anims: anims
			}
		};
	}

	static function popups(assets:Dynamic):Dynamic {
		var entry = (a:Dynamic) -> a?.assetPath != null ? {path: stripLibrary(a.assetPath), scale: a.scale ?? 1.0, pixel: a.isPixel == true} : null;
		var collect = (names:Array<String>, key:String->String) -> {
			var found:Dynamic = {};
			for (name in names) {
				var e = entry(Reflect.field(assets, key(name)));
				if (e != null)
					Reflect.setField(found, name, e);
			}
			return found;
		};
		return {
			folder: '',
			ratings: collect(['sick', 'good', 'bad', 'shit'], r -> 'judgement' + r.charAt(0).toUpperCase() + r.substr(1)),
			numbers: collect([for (n in 0...10) Std.string(n)], n -> 'comboNumber$n')
		};
	}

	static function countdown(assets:Dynamic):Dynamic {
		var engineSounds = ['intro3', 'intro2', 'intro1', 'introGo'];
		var keys = ['countdownThree', 'countdownTwo', 'countdownOne', 'countdownGo'];
		var modSounds = Lambda.foreach(keys, k -> {
			var a:Dynamic = Reflect.field(assets, k);
			return a?.data?.audioPath != null && Paths.getPath(stripLibrary(a.data.audioPath), 'sound') != null;
		});
		var steps:Array<Dynamic> = [];
		for (i in 0...4) {
			var a:Dynamic = Reflect.field(assets, keys[i]);
			var step:Dynamic = {};
			step.sound = {name: keys[i], path: modSounds ? stripLibrary(a.data.audioPath) : engineSounds[i]};
			if (a?.assetPath != null) {
				var scale:Float = a.scale ?? 1.0;
				step.props = {
					name: keys[i],
					path: stripLibrary(a.assetPath),
					folder: '',
					position: [0.0, 0.0],
					scale: [scale, scale],
					antialiasing: a.isPixel != true
				};
			}
			steps.push(step);
		}
		return {countdown: steps, soundFolder: modSounds ? '' : 'game/ui/countdown/default/'};
	}

	// V-Slice puts the strumline at x 48 and y 24 (the player at half the screen plus 48), this lands our arrows there - JloorDev
	public static function strumPosition(styleId:String, isPlayer:Bool):Null<Array<Float>> {
		var strum:Dynamic = readMod(VSlicePaths.rel('notestyle',
			['id' => styleId]))?.assets?.noteStrumline ?? readMod(VSlicePaths.rel('notestyleNew', ['id' => styleId]))?.assets?.noteStrumline;
		if (strum?.assetPath == null)
			return null;
		var scale:Float = strum.scale ?? 0.7;
		var size = frameSize(stripLibrary(strum.assetPath), prefixOf(strum.data, 'leftStatic')) ?? [154.0, 154.0];
		var shrink = (1 - scale) / 2;
		var lineX = 48 + (isPlayer ? flixel.FlxG.width / 2 : 0);
		return [lineX + 0.275 * 104 + 28 + num(strum.offsets, 0) - size[0] * shrink,
			24
			+ 30
			+ num(strum.offsets, 1)
			- size[1] * shrink - funkinIE.game.PlayStateConfig.strumLineY];
	}

	static function frameSize(path:String, prefix:Null<String>):Null<Array<Float>> {
		var xml = Library.findLib('images/$path.xml');
		if (xml == null)
			return null;
		var tag = ~/<SubTexture\b[^>]*>/;
		var rest = InfiniteUtil.readText(xml);
		while (tag.match(rest)) {
			var t = tag.matched(0);
			rest = tag.matchedRight();
			var name = ~/name="([^"]*)"/;
			if (prefix != null && (!name.match(t) || !StringTools.startsWith(name.matched(1), prefix)))
				continue;
			var w = attr(t, 'frameWidth') ?? attr(t, 'width');
			var h = attr(t, 'frameHeight') ?? attr(t, 'height');
			return w != null && h != null ? [w, h] : null;
		}
		return null;
	}

	static function attr(tag:String, key:String):Null<Float> {
		var r = new EReg('\\b$key="([-\\d.]+)"', '');
		return r.match(tag) ? Std.parseFloat(r.matched(1)) : null;
	}
}
