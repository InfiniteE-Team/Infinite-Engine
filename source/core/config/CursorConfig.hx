package core.config;

import core.schema.data.extensions.SpriteData.ObjectData;
import core.schema.data.extensions.SpriteData.AnimData;
import core.graphics.sprites.FunkinSprite;

class CursorConfig extends FunkinSprite {
	var cursorProps:ObjectData;

	var cursorAnims:AnimData;

	public function new(?x:Float = 0, ?y:Float = 0) {
		super(x, y);
	}

	public function loadCursor() {
		cursorProps = FormatJson.readJson(Paths.getPath('general/cursor/cursor', "json"));
		loadProps(cursorProps, 'general/cursor');

		var file = core.assets.Library.findLib('general/cursor/${cursorProps.path}.png');

		var rawBitmap:openfl.display.BitmapData = null;
		if (file != null && sys.FileSystem.exists(file))
			rawBitmap = openfl.display.BitmapData.fromFile(file);

		if (rawBitmap == null)
			return;

		var scaleX:Float = (cursorProps.scale != null && cursorProps.scale.length >= 1) ? cursorProps.scale[0] : 1.0;
		var scaleY:Float = (cursorProps.scale != null && cursorProps.scale.length >= 2) ? cursorProps.scale[1] : scaleX;

		var w = Std.int(rawBitmap.width * scaleX);
		var h = Std.int(rawBitmap.height * scaleY);

		if (w <= 0)
			w = rawBitmap.width;
		if (h <= 0)
			h = rawBitmap.height;

		if (scaleX != 1.0 || scaleY != 1.0) {
			var scaled = new openfl.display.BitmapData(w, h, true, 0x00000000);
			var matrix = new openfl.geom.Matrix();
			matrix.scale(scaleX, scaleY);
			scaled.draw(rawBitmap, matrix, null, null, null, (cursorProps.antialiasing == true));
			cursorBitmap = scaled;
		} else {
			cursorBitmap = rawBitmap;
		}

		FlxG.mouse.load(cursorBitmap);
		FlxG.mouse.visible = true;

		if (!clickHooked) {
			clickHooked = true;
			FlxG.signals.postUpdate.add(checkClick);
		}
	}

	static var cursorBitmap:openfl.display.BitmapData;
	static var clickHooked:Bool = false;
	static var bounceTween:flixel.tweens.FlxTween;

	static function checkClick():Void {
		if (FlxG.mouse.justPressed)
			bounce();
	}

	public static function bounce():Void {
		var container = FlxG.mouse.cursorContainer;
		if (container == null)
			return;

		if (bounceTween != null)
			bounceTween.cancel();

		bounceTween = flixel.tweens.FlxTween.num(0.65, 1, 0.4, {ease: flixel.tweens.FlxEase.backOut}, v -> {
			container.scaleX = container.scaleY = v;
		});
	}

	public static function refresh():Void {
		if (ConfigMain.cursor == null)
			return;
		if (cursorBitmap != null)
			FlxG.mouse.load(cursorBitmap);
	}
}
