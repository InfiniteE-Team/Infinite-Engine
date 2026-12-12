package funkin.graphics.video;

#if VIDEO_ALLOWED

class FunkinVideoSprite extends funkinIE.game.objects.cutscenes.SafeVideoSprite {
	public var zIndex:Int = 0;

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);
	}
}
#end
