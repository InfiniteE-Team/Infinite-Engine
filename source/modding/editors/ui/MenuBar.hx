package modding.editors.ui;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.group.FlxGroup;
import modding.editors.ui.MenuBar;
import modding.editors.gameplay.EditorWidgets;

typedef MenuItem = {
	var label:String;
	var ?shortcut:String;
	var ?action:Void->Void;
	var ?checked:Void->Bool;
	var ?separator:Bool;
}

typedef MenuDef = {
	var title:String;
	var items:Void->Array<MenuItem>;
}

class MenuBar extends FlxGroup {
	public static final HEIGHT:Int = 26;
	static final ROW_H:Int = 24;
	static final SEPARATOR_H:Int = 9;
	static final MIN_DROP_W:Int = 220;

	var dropW:Int = 220;

	var cam:flixel.FlxCamera;
	var menus:Array<MenuDef>;
	var tabX:Array<Float> = [];
	var tabW:Array<Float> = [];
	var tabBg:Array<FlxSprite> = [];
	var rightText:FlxText;
	var dropGroup:FlxGroup;

	var current:Array<MenuItem> = [];
	var rowTop:Array<Float> = [];
	var rowHeight:Array<Float> = [];
	var rowBg:Array<FlxSprite> = [];
	var openIndex:Int = -1;
	var hoverTab:Int = -1;
	var hoverRow:Int = -1;
	var dropX:Float = 0;
	var dropH:Float = 0;

	public var isOpen(get, never):Bool;

	function get_isOpen():Bool
		return openIndex >= 0;

	public function new(menus:Array<MenuDef>, cam:flixel.FlxCamera) {
		super();
		this.menus = menus;
		this.cam = cam;

		place(flixel.util.FlxGradient.createGradientFlxSprite(FlxG.width, HEIGHT, [0xFF461546, 0xFF030320], 1, 90));
		place(new FlxSprite(0, HEIGHT - 1).makeGraphic(FlxG.width, 1, EditorWidgets.CARD_BORDER));

		var x:Float = 6;
		var labels:Array<FlxText> = [];
		for (m in menus) {
			var label = new FlxText(x + 10, 5, 0, m.title, 13);
			label.setFormat(null, 13, FlxColor.WHITE, LEFT);
			var w:Float = label.width + 20;

			var bgSprite = new FlxSprite(x, 0).makeGraphic(Std.int(w), HEIGHT - 1, 0xFF34344A);
			bgSprite.visible = false;
			place(bgSprite);
			place(label);

			tabX.push(x);
			tabW.push(w);
			tabBg.push(bgSprite);
			labels.push(label);
			x += w;
		}

		rightText = new FlxText(0, 6, FlxG.width - 12, '', 12);
		rightText.setFormat(null, 12, EditorWidgets.MUTED, RIGHT);
		place(rightText);

		dropGroup = new FlxGroup();
		add(dropGroup);
	}

	function place(s:flixel.FlxObject):Void {
		s.scrollFactor.set(0, 0);
		s.cameras = [cam];
		add(s);
	}

	function placeDrop(s:flixel.FlxObject):Void {
		s.scrollFactor.set(0, 0);
		s.cameras = [cam];
		dropGroup.add(s);
	}

	public function setRightText(text:String):Void {
		if (rightText.text != text)
			rightText.text = text;
	}

	function tabAt(mx:Float):Int {
		for (i in 0...tabX.length) {
			if (mx >= tabX[i] && mx < tabX[i] + tabW[i])
				return i;
		}
		return -1;
	}

	function inDrop(mx:Float, my:Float):Bool {
		return isOpen && mx >= dropX && mx < dropX + dropW && my >= HEIGHT && my < HEIGHT + dropH;
	}

	function rowAt(mx:Float, my:Float):Int {
		if (!inDrop(mx, my))
			return -1;
		for (i in 0...current.length) {
			var top:Float = HEIGHT + rowTop[i];
			if (my >= top && my < top + rowHeight[i])
				return current[i].separator == true ? -1 : i;
		}
		return -1;
	}

	public function contains(mx:Float, my:Float):Bool {
		return my < HEIGHT || inDrop(mx, my);
	}

	function openMenu(i:Int):Void {
		clearDrop();
		openIndex = i;
		current = menus[i].items();

		var widest:Float = 0;
		for (item in current) {
			if (item.separator == true)
				continue;
			var prefix:String = item.checked != null ? '[x] ' : '';
			var l = new FlxText(0, 0, 0, prefix + item.label, 13);
			var k = new FlxText(0, 0, 0, item.shortcut ?? '', 11);
			var need:Float = l.width + (item.shortcut != null ? k.width + 36 : 0) + 28;
			l.destroy();
			k.destroy();
			if (need > widest)
				widest = need;
		}
		dropW = Std.int(Math.max(MIN_DROP_W, Math.min(widest, FlxG.width - 12)));

		dropX = Math.min(tabX[i], FlxG.width - dropW - 4);
		var y:Float = 4;
		for (item in current) {
			var h:Float = item.separator == true ? SEPARATOR_H : ROW_H;
			rowTop.push(y);
			rowHeight.push(h);
			y += h;
		}
		dropH = y + 4;

		placeDrop(new FlxSprite(dropX - 1, HEIGHT - 1).makeGraphic(dropW + 2, Std.int(dropH) + 2, EditorWidgets.CARD_BORDER));
		placeDrop(new FlxSprite(dropX, HEIGHT).makeGraphic(dropW, Std.int(dropH), 0xFA1B1B26));

		for (r in 0...current.length) {
			var item = current[r];
			var top:Float = HEIGHT + rowTop[r];

			if (item.separator == true) {
				placeDrop(new FlxSprite(dropX + 8, top + 4).makeGraphic(dropW - 16, 1, EditorWidgets.CARD_BORDER));
				rowBg.push(null);
				continue;
			}

			var hl = new FlxSprite(dropX + 3, top).makeGraphic(dropW - 6, ROW_H, 0xFF34344A);
			hl.visible = false;
			placeDrop(hl);
			rowBg.push(hl);

			var enabled:Bool = item.action != null;
			var prefix:String = '';
			if (item.checked != null)
				prefix = item.checked() ? '[x] ' : '[ ] ';

			var label = new FlxText(dropX + 12, top + 4, 0, prefix + item.label, 13);
			label.setFormat(null, 13, enabled ? FlxColor.WHITE : EditorWidgets.MUTED, LEFT);
			placeDrop(label);

			if (item.shortcut != null) {
				var key = new FlxText(dropX + dropW - 128, top + 6, 118, item.shortcut, 11);
				key.setFormat(null, 11, EditorWidgets.MUTED, RIGHT);
				placeDrop(key);
			}
		}
		updateTabs();
	}

	function clearDrop():Void {
		for (m in dropGroup.members) {
			if (m != null)
				m.destroy();
		}
		dropGroup.clear();
		current = [];
		rowTop = [];
		rowHeight = [];
		rowBg = [];
		hoverRow = -1;
	}

	public function close():Void {
		openIndex = -1;
		clearDrop();
		updateTabs();
	}

	function updateTabs():Void {
		for (i in 0...tabBg.length)
			tabBg[i].visible = i == openIndex || i == hoverTab;
	}

	public function hover(mx:Float, my:Float):Void {
		hoverTab = my < HEIGHT ? tabAt(mx) : -1;

		if (isOpen && hoverTab >= 0 && hoverTab != openIndex)
			openMenu(hoverTab);
		updateTabs();

		var row:Int = rowAt(mx, my);
		if (row != hoverRow) {
			if (hoverRow >= 0 && hoverRow < rowBg.length && rowBg[hoverRow] != null)
				rowBg[hoverRow].visible = false;
			hoverRow = row;
			if (row >= 0 && current[row].action != null && rowBg[row] != null)
				rowBg[row].visible = true;
		}
	}

	public function click(mx:Float, my:Float):Bool {
		if (my < HEIGHT) {
			var tab:Int = tabAt(mx);
			if (tab >= 0 && tab != openIndex)
				openMenu(tab);
			else
				close();
			return true;
		}

		if (isOpen) {
			var row:Int = rowAt(mx, my);
			if (row >= 0 && current[row].action != null) {
				var action = current[row].action;
				close();
				action();
			} else if (!inDrop(mx, my))
				close();
			return true;
		}

		return false;
	}
}
