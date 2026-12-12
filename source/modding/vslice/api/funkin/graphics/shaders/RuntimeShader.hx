package funkin.graphics.shaders;

// scripts can't extend FlxRuntimeShader so they extend this one - JloorDev
@:scriptable
class RuntimeShader extends flixel.addons.display.FlxRuntimeShader {
	public function new(?fragmentSource:String, ?vertexSource:String) {
		super(fragmentSource, vertexSource);
	}
}
