package funkin.graphics.shaders;

class AdjustColorShader extends flixel.system.FlxAssets.FlxShader {
	public var hue:Float = 0;
	public var saturation:Float = 0;
	public var contrast:Float = 0;
	public var brightness:Float = 0;

	public function new() {
		super();
	}
}
