package modding.editors.ui;

import flixel.FlxSprite;
import flixel.text.FlxText;

class ButtonPlus extends Button {
	override public function new(x:Float, y:Float, text:String, ?onClick:Void->Void, ?cam:core.graphics.Camera) {
		super(x, y, text, onClick, cam);

		remove(bg, true);
		bg.destroy();
		remove(label, true);
		label.destroy();

		bg = new FlxSprite();
		bg.loadGraphic(Paths.image('menus/editors/ui/+button'));
		bg.scale.set(0.6, 0.6);
		bg.updateHitbox();
		add(bg);

		label = new FlxText(bg.width + 10, 0, 0, text);
		label.setFormat(Paths.font('Funkin.otf'), 24, flixel.util.FlxColor.WHITE, 'left');
		label.y = (bg.height / 2) - (label.height / 2);
		add(label);
	}
}
