package funkinIE.game.objects.sprites.notes;

import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import flixel.graphics.frames.FlxFrame;
import core.schema.data.game.objects.NoteSkinData;

/**
 * Sustain drawn as a triangle strip that follows the note path.
 * Body and hold end share the mesh, so the cap bends with it.
 */
class NoteSustainTrail extends NoteSustain {
	public static var SEGMENT_PX:Float = 24;

	static inline var MAX_SEGMENTS:Int = 96;

	public var vertices:DrawData<Float> = new DrawData<Float>();
	public var indices:DrawData<Int> = new DrawData<Int>();
	public var uvtData:DrawData<Float> = new DrawData<Float>();

	var holdFrame:FlxFrame = null;
	var capFrame:FlxFrame = null;

	public function new(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0, length:Float,
			?noteType:String = 'normal', isSustainEnd:Bool = false) {
		super(strumTime, keys, x, y, noteSkinData, noteSkin, direction, length, noteType, isSustainEnd);
		setupSustainData();
	}

	override public function reinitSustain(strumTime:Float, keys:Int, x:Float, y:Float, noteSkinData:NoteSkinData, noteSkin:String, direction:Int = 0,
			length:Float, ?noteType:String = 'normal', isSustainEnd:Bool = false):Void {
		super.reinitSustain(strumTime, keys, x, y, noteSkinData, noteSkin, direction, length, noteType, isSustainEnd);

		setupSustainData();
		clearMesh();
	}

	override function loadSprite(noteSkinData:NoteSkinData) {
		super.loadSprite(noteSkinData);
		setupSustainData();
	}

	public function setupSustainData():Void {
		if (frames == null)
			return;
		var lane = direction % keys;
		holdFrame = firstFrame('note$lane-Hold') ?? frame;
		capFrame = firstFrame('note$lane-HoldEnd');
	}

	function firstFrame(name:String):Null<FlxFrame> {
		var anim = animation.getByName(name);
		return (anim != null && anim.frames.length > 0) ? frames.getByIndex(anim.frames[0]) : null;
	}

	function clearMesh():Void {
		vertices.length = 0;
		indices.length = 0;
		uvtData.length = 0;
	}

	override public function updateBody(songTime:Float):Void {
		clearMesh();

		var start = (isHeld && strumTime <= songTime) ? songTime : strumTime;
		var end = strumTime + length;
		bodyHeight = Math.max(0, end - start) * scrollMult;
		if (holdFrame == null || scrollMult <= 0)
			return;

		x = strum.x - strum.offset.x + strum.origin.x + (strum.frameWidth * 0.5 - strum.origin.x) * strum.scale.x;
		y = strum.y - strum.offset.y + strum.origin.y + (strum.frameHeight * 0.5 - strum.origin.y) * strum.scale.y;

		var modchart = funkinIE.game.PlayState.instance?.modchartSystem;
		var sign:Float = noteDownscroll ? -1 : 1;
		var pointAt = function(ms:Float):{x:Float, y:Float} {
			if (modchart == null)
				return {x: 0.0, y: (ms - songTime) * scrollMult * sign};
			return modchart.pathOffset(direction, songTime, ms, scrollMult, noteDownscroll);
		};

		if (end > start)
			addStrip(pointAt, start, end, holdFrame, holdFrame.frame.height * scale.y);

		if (capFrame != null && end >= songTime) {
			var capMs = capFrame.frame.height * scale.y / scrollMult;
			addStrip(pointAt, end, end + capMs, capFrame, 0);
		}
	}

	function addStrip(pointAt:Float->{x: Float, y: Float}, from:Float, to:Float, tex:FlxFrame, tileH:Float):Void {
		var count = Math.ceil((to - from) * scrollMult / SEGMENT_PX);
		count = count < 1 ? 1 : (count > MAX_SEGMENTS ? MAX_SEGMENTS : count);

		var points = [for (i in 0...count + 1) pointAt(from + (to - from) * i / count)];
		var dist:Array<Float> = [0];
		for (i in 1...points.length) {
			var dx = points[i].x - points[i - 1].x;
			var dy = points[i].y - points[i - 1].y;
			dist.push(dist[i - 1] + Math.sqrt(dx * dx + dy * dy));
		}

		var total = dist[count];
		if (total < 0.1)
			return;
		if (tileH <= 0)
			tileH = total;

		var halfW = tex.frame.width * scale.x * 0.5;
		var normals = [
			for (i in 0...points.length) {
				var a = points[i > 0 ? i - 1 : 0];
				var b = points[i < count ? i + 1 : count];
				var dx = b.x - a.x;
				var dy = b.y - a.y;
				var len = Math.sqrt(dx * dx + dy * dy);
				len > 0.001 ? {x: dy / len * halfW, y: -dx / len * halfW} : {x: halfW, y: 0.0};
			}
		];

		var sheetW:Float = tex.parent.width;
		var sheetH:Float = tex.parent.height;
		var left = (tex.frame.x + 0.5) / sheetW;
		var right = (tex.frame.x + tex.frame.width - 0.5) / sheetW;
		var top = (tex.frame.y + 0.5) / sheetH;
		var bottom = (tex.frame.y + tex.frame.height - 0.5) / sheetH;
		if (noteDownscroll) {
			var swap = left;
			left = right;
			right = swap;
		}

		for (i in 0...count) {
			var segment = dist[i + 1] - dist[i];
			if (segment < 0.001)
				continue;

			var d = dist[i];
			while (d < dist[i + 1] - 0.001) {
				var tile = Math.ceil((total - d) / tileH - 0.0001) - 1;
				var next = Math.min(dist[i + 1], total - tile * tileH);
				if (next <= d)
					next = dist[i + 1];

				var v0 = 1 - (total - d - tile * tileH) / tileH;
				var v1 = 1 - (total - next - tile * tileH) / tileH;

				var base = Std.int(vertices.length / 2);
				for (end in [{d: d, v: v0}, {d: next, v: v1}]) {
					var t = (end.d - dist[i]) / segment;
					var px = points[i].x + (points[i + 1].x - points[i].x) * t;
					var py = points[i].y + (points[i + 1].y - points[i].y) * t;
					var nx = normals[i].x + (normals[i + 1].x - normals[i].x) * t;
					var ny = normals[i].y + (normals[i + 1].y - normals[i].y) * t;
					var v = top + (bottom - top) * end.v;

					vertices.push(px - nx);
					vertices.push(py - ny);
					vertices.push(px + nx);
					vertices.push(py + ny);
					uvtData.push(left);
					uvtData.push(v);
					uvtData.push(right);
					uvtData.push(v);
				}
				for (offset in [0, 1, 2, 1, 3, 2])
					indices.push(base + offset);

				d = next;
			}
		}
	}

	override public function isOffscreen():Bool
		return false;

	@:access(core.graphics.Camera)
	override public function draw():Void {
		if (alpha == 0 || holdFrame == null || vertices.length == 0)
			return;
		for (camera in cameras) {
			if (!camera.visible || !camera.exists)
				continue;
			getScreenPosition(_point, camera);
			camera.drawTriangles(holdFrame.parent, vertices, indices, uvtData, null, _point, blend, false, antialiasing, colorTransform, shader);
		}
	}
}
