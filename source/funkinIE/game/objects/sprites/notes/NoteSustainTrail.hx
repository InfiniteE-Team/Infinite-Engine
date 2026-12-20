package funkinIE.game.objects.sprites.notes;

import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import core.graphics.shaders.hardcode.RGBShader;
import core.schema.data.game.objects.NoteSkinData;

/**
 * Triangle-mesh sustain trail (body only — the hold-end cap is a
 * separate NoteSustain sprite managed by NoteController).
 */
class NoteSustainTrail extends NoteSustain {
	public static var SEGMENTS:Int = 12;

	public var vertices:DrawData<Float> = new DrawData<Float>();
	public var indices:DrawData<Int> = new DrawData<Int>();
	public var uvtData:DrawData<Float> = new DrawData<Float>();

	public var graphicWidth:Float = 0;
	public var graphicHeight:Float = 0;

	public var meshOffsetX:Float = 20;
	public var meshOffsetY:Float = 50;

	public var noteTrailControl:funkinIE.game.controllers.notes.NoteController = null;

	public function new(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0, length:Float,
			?noteType:String = 'normal', isSustainEnd:Bool = false) {
		super(strumTime, keys, x, y, noteSkinData, noteSkin, direction, length, noteType, isSustainEnd);
		setupSustainData();
	}

	var holdFrame:flixel.graphics.frames.FlxFrame = null;

	public function setupSustainData():Void {
		if (frames == null)
			return;
		var holdAnim = isSustainEnd ? 'note$direction-HoldEnd' : 'note$direction-Hold';
		var anim = animation.getByName(holdAnim);
		holdFrame = (anim != null && anim.frames.length > 0) ? frames.getByIndex(anim.frames[0]) : frame;
		if (holdFrame != null)
			graphicWidth = holdFrame.frame.width * scale.x;
	}

	public function rebuildMesh(spawnX:Float, spawnY:Float, scaledH:Float, downscroll:Bool, songTime:Float = 0, scrollMult:Float = 1,
			modchart:funkinIE.game.modchart.ModchartSystem = null, lane:Int = 0, crochet:Float = 500):Void {
		var drawFrame = holdFrame ?? frame;
		if (drawFrame == null || scaledH <= 0.1) {
			visible = false;
			vertices.length = 0;
			indices.length = 0;
			uvtData.length = 0;
			return;
		}
		visible = true;
		graphicHeight = scaledH;

		spawnX += meshOffsetX;
		spawnY += meshOffsetY;

		var uv = drawFrame.uv;
		var uL:Float = uv.left;
		var uR:Float = uv.right;
		var vT:Float = uv.top;
		var vB:Float = uv.bottom;
		var uvTileH:Float = vB - vT;
		var framePixH:Float = drawFrame.frame.height;
		var uvAccum:Float = 0.0;

		var numVerts = SEGMENTS * 4;
		var numIdx = SEGMENTS * 6;
		if (vertices.length != numVerts * 2)
			vertices = new DrawData<Float>(numVerts * 2, true);
		if (indices.length != numIdx)
			indices = new DrawData<Int>(numIdx, true);
		if (uvtData.length != numVerts * 2)
			uvtData = new DrawData<Float>(numVerts * 2, true);

		var W:Float = graphicWidth;
		var halfW:Float = W * 0.5;

		var vertIdx:Int = 0;
		var idxIdx:Int = 0;
		var uvIdx:Int = 0;

		var clipStartMs:Float = isHeld ? Math.max(songTime, strumTime) : strumTime;
		var clipEndMs:Float = strumTime + length;

		var getPoint = function(t:Float):{x:Float, y:Float} {
			if (modchart == null)
				return {x: halfW, y: t * scaledH};
			var ms:Float = clipStartMs + (clipEndMs - clipStartMs) * t;
			var timeDiff:Float = ms - songTime;
			var beat:Float = crochet > 0 ? ms / crochet : 0.0;
			var wp = modchart.evaluateNotePos(lane, beat, timeDiff, scrollMult, downscroll);
			return {x: wp.x - spawnX + halfW, y: wp.y - spawnY};
		};

		for (i in 0...SEGMENTS) {
			var t0:Float = i / SEGMENTS;
			var t1:Float = (i + 1) / SEGMENTS;

			var p0 = getPoint(t0);
			var p1 = getPoint(t1);

			var dx:Float = p1.x - p0.x;
			var dy:Float = p1.y - p0.y;
			var len:Float = Math.sqrt(dx * dx + dy * dy);
			if (len < 0.001)
				continue;

			var nx:Float = (-dy / len) * halfW;
			var ny:Float = (dx / len) * halfW;

			var uvy0:Float = vT + ((uvAccum % framePixH) / framePixH) * uvTileH;
			uvAccum += len;
			var uvy1:Float = vT + ((uvAccum % framePixH) / framePixH) * uvTileH;

			var base:Int = Std.int(vertIdx / 2);

			vertices[vertIdx++] = p0.x - nx;
			vertices[vertIdx++] = p0.y - ny; // TL
			vertices[vertIdx++] = p0.x + nx;
			vertices[vertIdx++] = p0.y + ny; // TR
			vertices[vertIdx++] = p1.x - nx;
			vertices[vertIdx++] = p1.y - ny; // BL
			vertices[vertIdx++] = p1.x + nx;
			vertices[vertIdx++] = p1.y + ny; // BR

			uvtData[uvIdx++] = uL;
			uvtData[uvIdx++] = uvy0; // TL
			uvtData[uvIdx++] = uR;
			uvtData[uvIdx++] = uvy0; // TR
			uvtData[uvIdx++] = uL;
			uvtData[uvIdx++] = uvy1; // BL
			uvtData[uvIdx++] = uR;
			uvtData[uvIdx++] = uvy1; // BR

			indices[idxIdx++] = base; // TL
			indices[idxIdx++] = base + 1; // TR
			indices[idxIdx++] = base + 2; // BL
			indices[idxIdx++] = base + 1; // TR
			indices[idxIdx++] = base + 3; // BR
			indices[idxIdx++] = base + 2; // BL
		}
	}

	override public function reinitSustain(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0,
			length:Float, ?noteType:String = 'normal', isSustainEnd:Bool = false):Void {
		var prevSkin = this.noteSkin;
		var prevType = this.noteType;

		this.length = length;
		this.isSustainEnd = isSustainEnd;
		this.isHeld = false;
		this.parentNote = null;
		this.strumTime = strumTime;
		clipRect = null;

		reinit(strumTime, keys, x, y, noteSkinData, noteSkin, direction, noteType);

		var animName = isSustainEnd ? 'note$direction-HoldEnd' : 'note$direction-Hold';
		if (noteSkin != prevSkin || (noteType ?? 'normal') != (prevType ?? 'normal'))
			loadSprite(noteSkinData);
		else {
			playAnim(animName, true);
			RGBShader.applyByAnimation(this, noteSkinData, animName);
		}
		setupSustainData();
	}

	override function loadSprite(noteSkinData:NoteSkinData) {
		loadProps(noteSkinData.props, 'game/noteskins/$noteSkin/strumnotes');
		var animName = isSustainEnd ? 'note$direction-HoldEnd' : 'note$direction-Hold';
		playAnim(animName);
		RGBShader.applyByAnimation(this, noteSkinData, animName);
	}

	@:access(core.graphics.Camera)
	override public function draw():Void {
		var drawFrame = holdFrame ?? frame;
		if (alpha == 0 || drawFrame == null || vertices == null || vertices.length == 0)
			return;
		var drawGraphic = drawFrame.parent;
		for (camera in cameras) {
			if (!camera.visible || !camera.exists)
				continue;
			getScreenPosition(_point, camera).subtract(offset);
			camera.drawTriangles(drawGraphic, vertices, indices, uvtData, null, _point, blend, true, antialiasing, colorTransform, shader);
		}
	}
}
