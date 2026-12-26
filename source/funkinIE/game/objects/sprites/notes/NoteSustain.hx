package funkinIE.game.objects.sprites.notes;

import core.graphics.sprites.FunkinSprite;
import core.schema.data.extensions.SpriteData.ObjectData;
import core.graphics.shaders.hardcode.RGBShader;
import core.schema.data.game.objects.NoteSkinData;

class NoteSustain extends Note {
	public var length:Float = 0;

	public var isHeld:Bool = false;

	public var parentNote:NoteSustain = null;

	public var wasNoteHit:Bool = false;

	public var isSustainEnd:Bool = false;

	public var bodyHeight(default, null):Float = 0;

	var baseScaleX:Float = 1.0;
	var baseScaleY:Float = 1.0;

	public function new(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0, length:Float,
			?noteType:String = 'normal', isSustainEnd:Bool = false) {
		this.length = length;
		this.isSustainEnd = isSustainEnd;
		super(strumTime, keys, x, y, noteSkinData, noteSkin, direction, noteType);
		baseScaleX = scale.x;
		baseScaleY = scale.y;
	}

	override public function reinit(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0,
			?noteType:String = 'normal') {
		setPosition(x, y);
		this.keys = keys;
		this.direction = direction;
		this.strumTime = strumTime;
		this.noteType = noteType ?? 'normal';
		this.noteSkin = noteSkin;
		@:privateAccess this.noteSkinData = noteSkinData;
		wasGoodHit = false;
		canBeHit = false;
		mustPress = false;
		tooLate = false;
		wasMissed = false;
		rating = 'sick';
		strum = null;
		noteControl = null;
		alpha = 1;
		visible = true;
	}

	public function reinitSustain(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0, length:Float,
			?noteType:String = 'normal', isSustainEnd:Bool = false) {
		var prevSkin = this.noteSkin;
		var prevType = this.noteType;
		this.length = length;
		this.isSustainEnd = isSustainEnd;
		this.isHeld = false;
		this.wasNoteHit = false;
		this.parentNote = null;
		this.clipRect = null;

		scale.set(baseScaleX, baseScaleY);

		reinit(strumTime, keys, x, y, noteSkinData, noteSkin, direction, noteType);

		var animName = isSustainEnd ? 'note$direction-HoldEnd' : 'note$direction-Hold';

		if (noteSkin != prevSkin || (noteType ?? 'normal') != (prevType ?? 'normal'))
			loadSprite(noteSkinData);
		else {
			playAnim(animName, true);
			RGBShader.applyByAnimation(this, noteSkinData, animName);
		}
	}

	override function loadSprite(noteSkinData:NoteSkinData) {
		loadProps(noteSkinData.props, 'game/noteskins/$noteSkin/strumnotes');
		var animName = isSustainEnd ? 'note$direction-HoldEnd' : 'note$direction-Hold';
		playAnim(animName);
		RGBShader.applyByAnimation(this, noteSkinData, animName);

		baseScaleX = scale.x;
		baseScaleY = scale.y;
	}

	public function updateBody(songTime:Float):Void {
		var scx = strum.x - strum.offset.x + strum.frameWidth * strum.scale.x * 0.5;
		x = scx - frameWidth * scale.x * 0.5;
		var strumMid = strum.y + (strum.frameHeight * 0.5) - (strum.offset.y * 1.45);

		if (isHeld && strumTime <= songTime) {
			bodyHeight = Math.max(0, (strumTime + length) - songTime) * scrollMult;
			scale.y = bodyHeight / frameHeight;
			y = noteDownscroll ? (strumMid - bodyHeight) : strumMid;
		} else {
			bodyHeight = length * scrollMult;
			scale.y = bodyHeight / frameHeight;
			var td = strumTime - songTime;
			var sy = noteDownscroll ? (strum.y - (td * scrollMult)) : (strum.y + (td * scrollMult));
			y = noteDownscroll ? (sy + strum.frameHeight * 0.5 - bodyHeight) : (sy + strum.frameHeight * 0.5);
		}
		offset.y = 0;
		clipRect = null;
	}

	public function updateEnd(body:NoteSustain):Void {
		// the trail draws its own end
		if ((body is NoteSustainTrail)) {
			alpha = 0;
			return;
		}
		x = body.x;
		origin.y = 0;
		flipY = noteDownscroll;
		var endH = frameHeight * scale.y;
		y = noteDownscroll ? body.y - endH : body.y + (body.frameHeight * body.scale.y);

		var strumMid = strum.y + (strum.frameHeight * 0.5) - strum.offset.y;
		var passed = noteDownscroll ? y >= strumMid : y <= strumMid;
		alpha = (passed ? 0.0 : 1.0) * (strumline?.alpha ?? 1.0);
	}

	public inline function hasEnded(songTime:Float):Bool
		return strumTime + length < songTime;

	override public function isOffscreen():Bool
		return noteDownscroll ? (y - offset.y > FlxG.height) : (y + bodyHeight < 0);
}
