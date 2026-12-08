package core.graphics.sprites;

/**
 * Base `FunkinSprite` extension with an ID-based lookup registry for fast access
 * and automatic cleanup when destroyed.
 */
@:nullSafety
class FunkinSpriteRegistry extends FunkinSprite {
	public static var instance:FunkinSpriteRegistry = new FunkinSpriteRegistry("registry_root", 0, 0);

	public var id:Null<String>;
	public var registry:Map<String, FunkinSprite> = new Map();

	public function new(?id:String, x:Float = 0, y:Float = 0) {
		super(x, y);
		this.id = id;
		if (id != null) {
			registry.set(id, this);
		}
	}

	public function get(id:String):Null<FunkinSprite> {
		return registry.get(id);
	}

	public function hasId(id:String):Bool {
		return registry.exists(id);
	}

	override public function destroy():Void {
		if (id != null)
			registry.remove(id);
		super.destroy();
	}
}
