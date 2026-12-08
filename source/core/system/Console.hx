package core.system;

import flixel.text.FlxText;
import flixel.util.FlxTimer;
import flixel.tweens.FlxTween;
import flixel.group.FlxSpriteGroup;

/**
 * Console within the game window!
 * You will see logs, which can be disabled in the Debug section of the Options Menu.
 * Use the `Console.log` (msg:String) if you want your message to appear in the console.
 * It will also be visible in your terminal.
 */
class Console {
	static var textGroup:FlxSpriteGroup;
	static var plugin:TracePlugin;
	static var messages:Array<{
		text:String,
		color:Int,
		timer:FlxTimer,
		label:FlxText
	}> = [];
	static final DURATION:Float = 7.0;

	public static function init() {
		if (textGroup != null)
			return;

		textGroup = new FlxSpriteGroup();
		textGroup.scrollFactor.set(0, 0);
		updateVisibility();

		plugin = new TracePlugin(textGroup);
		FlxG.plugins.addPlugin(plugin);
	}

	public static function updateVisibility() {
		if (textGroup != null) {
			var showLogs:Bool = false;
			try {
				showLogs = SaveData.data != null && SaveData.data.logInScreen;
			} catch (e:Dynamic) {
				showLogs = false;
			}
			textGroup.visible = showLogs;
		}
	}

	static function origin(pos:haxe.PosInfos):String {
		if (pos == null)
			return '';

		var cls = pos.className == null ? '?' : pos.className.split('.').pop();
		return '[$cls.${pos.methodName}:${pos.lineNumber}] ';
	}

	public static function log(text:String, ?isError:Bool = false, ?pos:haxe.PosInfos) {
		var plain = text;
		text = origin(pos) + text;

		if (textGroup != null && textGroup.members == null)
			textGroup = null;
		if (textGroup == null)
			init();

		updateVisibility();

		if (textGroup != null && !textGroup.visible) {
			haxe.Log.trace(plain, pos);
			return;
		}

		if (FlxG.cameras.list.length > 0)
			textGroup.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

		var color = isError ? 0xFFFF0000 : 0xFFFFFFFF;

		for (m in messages) {
			if (m.text == text) {
				m.timer.reset(DURATION);
				return;
			}
		}

		var entry:{
			text:String,
			color:Int,
			timer:FlxTimer,
			label:FlxText
		} = {
			text: text,
			color: color,
			timer: null,
			label: null
		};

		var yOffset = 10.0 + messages.length * 15;
		var label = new FlxText(10, yOffset, 0, text, 12);
		label.setFormat(null, 12, color, "left", OUTLINE, 0xFF000000);
		label.alpha = 0;
		textGroup.add(label);
		entry.label = label;

		FlxTween.tween(label, {alpha: 1}, 0.2);

		entry.timer = new FlxTimer().start(DURATION, (_) -> {
			FlxTween.tween(label, {alpha: 0}, 0.5, {
				onComplete: (_) -> {
					messages.remove(entry);
					textGroup.remove(label, true);
					label.destroy();
					refreshDisplay();
				}
			});
		});

		messages.push(entry);

		if (messages.length > 10) {
			var oldest = messages.shift();
			if (oldest.timer != null)
				oldest.timer.cancel();
			FlxTween.cancelTweensOf(oldest.label);
			if (oldest.label != null) {
				textGroup.remove(oldest.label, true);
				oldest.label.destroy();
			}
		}

		haxe.Log.trace(plain, pos);
	}

	static function refreshDisplay() {
		if (FlxG.cameras.list.length > 0)
			textGroup.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		var yOffset = 10.0;
		for (m in messages) {
			if (m.label != null) {
				FlxTween.tween(m.label, {y: yOffset}, 0.15);
				yOffset += 15;
			}
		}
	}

	public static function clear() {
		for (m in messages) {
			if (m.timer != null) {
				m.timer.cancel();
				m.timer.destroy();
			}
			FlxTween.cancelTweensOf(m.label);
			if (m.label != null) {
				textGroup.remove(m.label, true);
				m.label.destroy();
			}
		}
		messages = [];
	}
}
