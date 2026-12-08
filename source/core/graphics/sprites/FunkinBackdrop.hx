package core.graphics.sprites;

/**
 * A copy of `FlxBackdrop` but extending `FunkinSprite`.
 */
@:nullSafety
class FunkinBackdrop extends FunkinSprite {
	public var velocityX:Float = 0;
	public var velocityY:Float = 0;

	public var repeatX:Bool = true;
	public var repeatY:Bool = true;

	public var spacingX:Float = 0;
	public var spacingY:Float = 0;

	var offsetX:Float = 0;
	var offsetY:Float = 0;

	public function new(x:Float = 0, y:Float = 0, velocityX:Float = 0, velocityY:Float = 0, repeatX:Bool = true, repeatY:Bool = true) {
		super(x, y);
		this.velocityX = velocityX;
		this.velocityY = velocityY;
		this.repeatX = repeatX;
		this.repeatY = repeatY;
		moves = false;
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		if (velocityX != 0) {
			offsetX += velocityX * elapsed;
			offsetX %= (frameWidth + spacingX);
		}
		if (velocityY != 0) {
			offsetY += velocityY * elapsed;
			offsetY %= (frameHeight + spacingY);
		}
	}

	override public function draw():Void {
		if (graphic == null || frameWidth == 0 || frameHeight == 0)
			return;

		var tileW = frameWidth + spacingX;
		var tileH = frameHeight + spacingY;

		var cam = cameras[0] ?? FlxG.camera;

		var zoomMarginX = (cam.width / cam.zoom - cam.width) * 0.5;
		var zoomMarginY = (cam.height / cam.zoom - cam.height) * 0.5;

		var viewLeft = (cam.scroll.x * scrollFactor.x) - zoomMarginX;
		var viewTop = (cam.scroll.y * scrollFactor.y) - zoomMarginY;

		var cols = repeatX ? Math.ceil((cam.width / cam.zoom) / tileW) + 2 : 1;
		var rows = repeatY ? Math.ceil((cam.height / cam.zoom) / tileH) + 2 : 1;

		var startCol = repeatX ? Math.floor((viewLeft - x - offsetX) / tileW) : 0;
		var startRow = repeatY ? Math.floor((viewTop - y - offsetY) / tileH) : 0;

		var ox = x;
		var oy = y;

		for (row in 0...rows) {
			for (col in 0...cols) {
				x = ox + (repeatX ? (startCol + col) * tileW : 0) + offsetX;
				y = oy + (repeatY ? (startRow + row) * tileH : 0) + offsetY;
				super.draw();
			}
		}

		x = ox;
		y = oy;
	}
}
