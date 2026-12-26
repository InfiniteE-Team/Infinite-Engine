package core.graphics;

import animate.internal.RenderTexture;
import flash.geom.ColorTransform;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.math.FlxPoint;
import flixel.math.FlxMatrix;
import flixel.system.FlxAssets.FlxShader;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import core.graphics.shaders.CustomBlendShader;
import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;

@:nullSafety
@:access(openfl.display.DisplayObject)
@:access(openfl.display.BitmapData)
@:access(openfl.display3D.Context3D)
@:access(openfl.display3D.textures.TextureBase)
@:access(flixel.graphics.FlxGraphic)
@:access(flixel.graphics.frames.FlxFrame)
@:access(openfl.display.OpenGLRenderer)
@:access(openfl.geom.ColorTransform)
class Camera extends flixel.FlxCamera {
	private static inline function getBlendInt(blendStr:String):Int {
		return switch (blendStr) {
			case "overlay": 4;
			case "hardlight": 5;
			case "darken": 6;
			case "lighten": 7;
			case "difference": 8;
			case "exclusion": 9;
			case "hue": 10;
			case "saturation": 11;
			case "color": 12;
			case "luminosity": 13;
			case "invert": 14;
			case "softlight": 15;
			default: -1;
		}
	}

	var blendShader:CustomBlendShader;
	var backgroundFrame:FlxFrame;
	var blendRenderTexture:Null<RenderTexture>;
	var backgroundRenderTexture:Null<RenderTexture>;
	var cameraTexture:Null<FixedBitmapData>;
	var cameraMatrix:FlxMatrix;
	var rotatedVertices:DrawData<Float> = new DrawData<Float>();

	@:nullSafety(Off)
	public function new(?x:Float = 0.0, ?y:Float = 0.0, ?width:Int = 0, ?height:Int = 0, ?zoom:Float = 0.0) {
		super(x, y, width, height, zoom);

		blendShader = new CustomBlendShader();
		backgroundFrame = new FlxFrame(new FlxGraphic('', null));
		backgroundFrame.frame = new flixel.math.FlxRect();
		blendRenderTexture = new RenderTexture(this.width, this.height);
		backgroundRenderTexture = new RenderTexture(this.width, this.height);
		cameraMatrix = new FlxMatrix();
		cameraTexture = FixedBitmapData.create(this.width, this.height);

		pruneEmptyFilters();
	}

	// openfl crashes cloning a null filter -JloorDev
	override function render():Void {
		if (filters != null && Lambda.exists(filters, f -> f == null))
			pruneEmptyFilters();
		super.render();
	}

	public function pruneEmptyFilters():Void {
		if (filters == null)
			return;
		filters = filters.filter(f -> f != null);
		if (filters.length == 0)
			filters = null;
	}

	override function set_angle(val:Float):Float {
		return angle = val;
	}

	override function drawPixels(?frame:FlxFrame, ?pixels:BitmapData, matrix:FlxMatrix, ?transform:ColorTransform, ?blend:BlendMode, ?smoothing:Bool = false,
			?shader:FlxShader):Void {
		if (!FlxG.renderBlit && angle != 0) {
			matrix.translate(-width / 2, -height / 2);
			var rad:Float = angle * Math.PI / 180;
			matrix.rotateWithTrig(Math.cos(rad), Math.sin(rad));
			matrix.translate(width / 2, height / 2);
		}

		var blendStr = blend != null ? @:privateAccess blend.toString().toLowerCase() : null;
		var blendIndex = blendStr != null ? getBlendInt(blendStr) : -1;

		if (blendIndex != -1) {
			if (cameraTexture == null)
				cameraTexture = FixedBitmapData.create(this.width, this.height);
			BitmapDataUtil.drawCameraScreen(cameraTexture, this);

			backgroundFrame.frame.set(0, 0, this.width, this.height);
			this.clearDrawStack();
			this.canvas.graphics.clear();

			if (blendRenderTexture == null)
				blendRenderTexture = new RenderTexture(this.width, this.height);
			if (backgroundRenderTexture == null)
				backgroundRenderTexture = new RenderTexture(this.width, this.height);

			blendRenderTexture.init(this.width, this.height);
			blendRenderTexture.drawToCamera((cam, frameMatrix) -> {
				var px:Float = width / 2;
				var py:Float = height / 2;
				frameMatrix.copyFrom(matrix);
				frameMatrix.translate(-px, -py);
				frameMatrix.scale(this.scaleX, this.scaleY);
				frameMatrix.translate(px, py);
				cam.drawPixels(frame, pixels, frameMatrix, transform, null, smoothing, shader);
			});
			blendRenderTexture.render();

			blendShader.sourceSwag = blendRenderTexture.graphic.bitmap;
			blendShader.backgroundSwag = cameraTexture;
			blendShader.blendSwag = blendIndex;

			backgroundFrame.parent.bitmap = blendRenderTexture.graphic.bitmap;

			var scale:Float = Math.max(1, openfl.Lib.current.stage.window.scale);
			backgroundRenderTexture.init(Std.int(this.width * scale), Std.int(this.height * scale));
			backgroundRenderTexture.drawToCamera((cam, mat) -> {
				cam.zoom = this.zoom;
				mat.scale(scale, scale);
				cam.drawPixels(backgroundFrame, null, mat, canvas.transform.colorTransform, null, false, blendShader);
			});
			backgroundRenderTexture.render();

			cameraMatrix.identity();
			cameraMatrix.scale(1 / (this.scaleX * scale), 1 / (this.scaleY * scale));
			cameraMatrix.translate((width - width / this.scaleX) * 0.5, (height - height / this.scaleY) * 0.5);

			super.drawPixels(backgroundRenderTexture.graphic.imageFrame.frame, null, cameraMatrix, null, null, smoothing, null);
		} else {
			super.drawPixels(frame, pixels, matrix, transform, blend, smoothing, shader);
		}
	}

	// triangles (sustain trails, FlxStrip) don't go through drawPixels

	@:nullSafety(Off)
	override function drawTriangles(graphic:FlxGraphic, vertices:DrawData<Float>, indices:DrawData<Int>, uvtData:DrawData<Float>, ?colors:DrawData<Int>,
			?position:FlxPoint, ?blend:BlendMode, repeat:Bool = false, smoothing:Bool = false, ?transform:ColorTransform, ?shader:FlxShader):Void {
		if (!FlxG.renderBlit && angle != 0) {
			var offsetX:Float = position != null ? position.x : 0;
			var offsetY:Float = position != null ? position.y : 0;
			if (position != null)
				position.putWeak();
			position = null;

			var rad:Float = angle * Math.PI / 180;
			var cos:Float = Math.cos(rad);
			var sin:Float = Math.sin(rad);
			var centerX:Float = width / 2;
			var centerY:Float = height / 2;

			rotatedVertices.length = vertices.length;
			var i:Int = 0;
			while (i < vertices.length) {
				var dx:Float = vertices[i] + offsetX - centerX;
				var dy:Float = vertices[i + 1] + offsetY - centerY;
				rotatedVertices[i] = centerX + dx * cos - dy * sin;
				rotatedVertices[i + 1] = centerY + dx * sin + dy * cos;
				i += 2;
			}
			vertices = rotatedVertices;
		}
		super.drawTriangles(graphic, vertices, indices, uvtData, colors, position, blend, repeat, smoothing, transform, shader);
	}

	override function destroy():Void {
		super.destroy();
		if (blendRenderTexture != null) {
			blendRenderTexture.destroy();
			blendRenderTexture = null;
		}
		if (backgroundRenderTexture != null) {
			backgroundRenderTexture.destroy();
			backgroundRenderTexture = null;
		}
		if (cameraTexture != null) {
			cameraTexture.dispose();
			cameraTexture = null;
		}
	}
}
