package modding.editors;

class StageEditor extends MusicBeatState {
	var stage:funkinIE.game.objects.sprites.Stage;

	var pieces:Array<core.graphics.sprites.FunkinSprite> = [];

	public function new() {
        super();
    }

	override public function create() {
		super.create();

		if (FlxG.mouse != null)
			FlxG.mouse.visible = true;
	}
}
