package core.graphics.shaders;

import core.graphics.Camera;
import openfl.filters.ShaderFilter;
import flixel.addons.display.FlxRuntimeShader;

class CustomShader {
	static var appliedFilters:Map<Camera, Array<ShaderFilter>> = new Map();

	public static function fromString(code:String):FlxRuntimeShader {
		return new FlxRuntimeShader(code);
	}

	public static function loadShader(name:String):FlxRuntimeShader {
		var shaderPath = Paths.shader('$name');
		return new FlxRuntimeShader(sys.io.File.getContent(shaderPath));
	}

	public static function applyToCamera(shader:Dynamic, cam:Camera):FlxRuntimeShader {
		return applyToCameras(shader, [cam]);
	}

	public static function applyToCameras(shader:Dynamic, cameras:Array<Camera>):FlxRuntimeShader {
		var sh:FlxRuntimeShader = Std.isOfType(shader, String) ? loadShader(shader) : cast shader;
		if (sh == null)
			return null;

		for (cam in cameras) {
			if (cam == null)
				continue;

			var filter = new ShaderFilter(sh);
			if (cam.filters == null)
				cam.filters = [filter];
			else
				cam.filters.push(filter);

			if (!appliedFilters.exists(cam))
				appliedFilters.set(cam, []);
			appliedFilters.get(cam).push(filter);
		}

		return sh;
	}

	public static function removeFromCamera(sh:FlxRuntimeShader, cam:Camera):Void {
		if (cam.filters == null)
			return;
		cam.filters = cam.filters.filter(f -> {
			var sf = Std.downcast(f, ShaderFilter);
			return sf == null || sf.shader != sh;
		});
		cam.pruneEmptyFilters();
	}

	public static function clearAll():Void {
		for (cam in appliedFilters.keys()) {
			if (!appliedFilters.exists(cam))
				continue;

			var filters = appliedFilters.get(cam);
			if (cam.filters != null) {
				cam.filters = cam.filters.filter(f -> {
					var sf = Std.downcast(f, ShaderFilter);
					return sf == null || !filters.contains(sf);
				});
				cam.pruneEmptyFilters();
			}
			appliedFilters.remove(cam);
		}
		appliedFilters.clear();
	}
}
