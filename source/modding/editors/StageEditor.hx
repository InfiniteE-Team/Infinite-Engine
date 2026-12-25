package modding.editors;

import haxe.Json;
import flixel.FlxSprite;
import core.api.platforms.DesktopAPI;
import core.schema.data.game.objects.StageData;
import funkinIE.game.controllers.CharacterController;
import funkinIE.game.objects.sprites.Character;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkinIE.game.objects.sprites.Stage;
import modding.editors.ui.MenuBar;
import core.graphics.Camera;
import modding.scripting.types.ScriptClass;

private typedef StageSnapshot = {
	var json:String;
	var selectedIndex:Int;
}

private enum SelectTarget {
	None;
	StageElement(dataIndex:Int);
	CharActor(id:String);
}

class StageEditor extends MusicBeatState {
	public var defaultZoom:Float = 0.4;
	public var curStage:String = 'stage';

	var camEditor:Camera;
	var camHud:Camera;
	var menuBar:MenuBar;

	var stageView:Stage;

	var chars:CharacterController;

	var selectionBox:FlxSprite;

	var selectedTarget:SelectTarget = None;

	var selectedIndex:Int = -1;
	var draggingElement:Bool = false;
	var dragOffset:FlxPoint = FlxPoint.get();

	var panningCamera:Bool = false;
	var lastMouseScreen:FlxPoint = FlxPoint.get();

	var gridSnap:Int = 16;
	var snapEnabled:Bool = true;
	var showChars:Bool = true;
	var previewAnchorFeet:Bool = true;
	var previewBeat:Float = 0;

	var undoStack:Array<StageSnapshot> = [];
	var redoStack:Array<StageSnapshot> = [];
	var dirty:Bool = false;

	public function new(?curStage:String = 'stage') {
		super();
		this.curStage = curStage ?? 'stage';
	}

	override public function create() {
		super.create();

		if (FlxG.mouse != null)
			FlxG.mouse.visible = true;

		MasterAudio.playMusic(Paths.music('menus/editors/artistic-expression/artistic-expression'), 0.6, 137);

		if (core.ui.FPSCounter.instance != null)
			core.ui.FPSCounter.instance.visible = false;

		createCameras();
		stageBuild();
		editorHUD();
	}

	function createCameras() {
		camEditor = new Camera();
		camEditor.zoom = defaultZoom;

		camHud = new Camera();
		camHud.bgColor = 0x00000000;

		FlxG.cameras.reset(camEditor);
		FlxG.cameras.add(camHud, false);
	}

	function stageBuild() {
		clearStageView();

		stageView = new Stage(curStage);
		stageView.cameras = [camEditor];
		add(stageView);

		if (stageView.stageData != null) {
			defaultZoom = stageView.stageData.defaultZoom;
			camEditor.zoom = defaultZoom;
		}

		rebuildCharacters();

		selectionBox = new FlxSprite();
		selectionBox.cameras = [camEditor];
		selectionBox.visible = false;
		add(selectionBox);
	}

	function clearStageView() {
		if (selectionBox != null) {
			remove(selectionBox, true);
			selectionBox.destroy();
			selectionBox = null;
		}
		if (chars != null) {
			chars.destroy();
			chars = null;
		}
		if (stageView != null) {
			if (stageView.charLayer != null)
				stageView.charLayer.clear();
			remove(stageView, true);
			stageView.destroy();
			stageView = null;
		}
	}

	function rebuildCharacters() {
		if (chars != null) {
			chars.destroy();
			chars = null;
		}
		if (!showChars || stageView == null)
			return;

		chars = new CharacterController();
		stageView.charLayer.add(chars);

		var hideGF = stageView.stageData?.hideGF ?? false;
		var entries = [{id: 'bf', name: 'bf', role: 'bf'}, {id: 'dad', name: 'dad', role: 'dad'}];
		if (!hideGF)
			entries.push({id: 'gf', name: 'gf', role: 'gf'});

		for (entry in entries) {
			chars.loadCharacter(entry.id, entry.name, entry.role, stageView.charLayer, null);
			var char = cast(chars.get(entry.id), Character);
			if (char != null)
				stageView.applyCharProps(char, entry.id, entry.role);
		}
		syncGFVisibility();
	}

	function editorHUD() {
		menuBar = new MenuBar(buildMenus(), camHud);
		menuBar.cameras = [camHud];
		add(menuBar);
	}

	function buildMenus():Array<MenuDef> {
		function item(label:String, ?shortcut:String, ?action:Void->Void, ?checked:Void->Bool):MenuItem {
			return {
				label: label,
				shortcut: shortcut,
				action: action,
				checked: checked
			};
		}
		var line:MenuItem = {label: '', separator: true};

		return [
			{
				title: 'File',
				items: () -> [
					item('New Stage', '${DesktopAPI.commandKey}+N', newStage),
					item('Import Stage...', '${DesktopAPI.commandKey}+O', importStage),
					line,
					item(dirty ? 'Save*' : 'Save', '${DesktopAPI.commandKey}+S', saveStage),
					line,
					item('Leave editor', 'Esc', leaveEditor)
				]
			},
			{
				title: 'Edit',
				items: () -> [
					item('Undo', '${DesktopAPI.commandKey}+Z', undo),
					item('Redo', '${DesktopAPI.commandKey}+Y', redo),
					line,
					item('Duplicate', '${DesktopAPI.commandKey}+D', duplicateSelected),
					item('Delete', 'Del', deleteSelected)
				]
			},
			{
				title: 'Stage',
				items: () -> [
					item('Add Sprite', null, () -> addElement('sprite')),
					item('Add Animated Prop', null, () -> addElement('animated')),
					item('Add Backdrop', null, () -> addElement('backdrop')),
					item('Add Solid', null, () -> addElement('solid')),
					line,
					item('Bring Forward (zIndex +1)', ']', () -> adjustZIndex(1)),
					item('Send Backward (zIndex -1)', '[', () -> adjustZIndex(-1)),
					line,
					item('Toggle hideGF', null, toggleHideGF, () -> stageView?.stageData?.hideGF ?? false),
					item('Zoom In', '=', () -> setZoom(camEditor.zoom + 0.1)),
					item('Zoom Out', '-', () -> setZoom(camEditor.zoom - 0.1))
				]
			},
			{
				title: 'View',
				items: () -> [
					item('Grid Snap (${gridSnap}px)', 'G', () -> snapEnabled = !snapEnabled, () -> snapEnabled),
					item('Character', null, () -> {
						showChars = !showChars;
						rebuildCharacters();
					}, () -> showChars),
					item('Preview anchorFeet', null, () -> {
						previewAnchorFeet = !previewAnchorFeet;
						rebuildCharacters();
					}, () -> previewAnchorFeet),
					item('Reset Camera', 'R', resetCamera)
				]
			},
			{
				title: 'Preview',
				items: () -> [item('Trigger Beat Dance', 'B', triggerBeatDance)]
			}
		];
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		handleShortcuts();
		var menuBlocking = handleMenuBar();

		if (!menuBlocking) {
			handleCameraControls();
			handleSelectionAndDrag();
		}
		updateSelectionBox();

		if (Controls.BACK)
			leaveEditor();
	}

	function handleShortcuts() {
		if (!DesktopAPI.ctrl)
			return;

		if (FlxG.keys.justPressed.Z) {
			if (FlxG.keys.pressed.SHIFT)
				redo() else
				undo();
		} else if (FlxG.keys.justPressed.Y) {
			redo();
		} else if (FlxG.keys.justPressed.S) {
			saveStage();
		} else if (FlxG.keys.justPressed.D) {
			duplicateSelected();
		}
	}

	function handleCameraControls() {
		if (FlxG.mouse.wheel != 0)
			setZoom(camEditor.zoom + FlxG.mouse.wheel * 0.05);

		var wantsPan = FlxG.mouse.pressedMiddle || (FlxG.keys.pressed.SPACE && FlxG.mouse.pressed);
		if (wantsPan && !panningCamera) {
			panningCamera = true;
			lastMouseScreen.set(FlxG.mouse.screenX, FlxG.mouse.screenY);
		} else if (!wantsPan) {
			panningCamera = false;
		}

		if (panningCamera) {
			var dx = (FlxG.mouse.screenX - lastMouseScreen.x) / camEditor.zoom;
			var dy = (FlxG.mouse.screenY - lastMouseScreen.y) / camEditor.zoom;
			camEditor.scroll.x -= dx;
			camEditor.scroll.y -= dy;
			lastMouseScreen.set(FlxG.mouse.screenX, FlxG.mouse.screenY);
		}
	}

	function isMouseOverMenuBar():Bool {
		if (menuBar == null || !menuBar.visible)
			return false;
		var p = FlxG.mouse.getScreenPosition(camHud);
		var inside = menuBar.contains(p.x, p.y);
		p.put();
		return inside;
	}

	function handleMenuBar():Bool {
		if (menuBar == null || !menuBar.visible)
			return false;

		var p = FlxG.mouse.getScreenPosition(camHud);
		menuBar.hover(p.x, p.y);

		var consumed = false;
		if (FlxG.mouse.justPressed) {
			if (menuBar.click(p.x, p.y)) {
				consumed = true;
			} else if (menuBar.isOpen) {
				menuBar.close();
			}
		}

		var blocking = consumed || menuBar.isOpen || menuBar.contains(p.x, p.y);
		p.put();
		return blocking;
	}

	function handleSelectionAndDrag() {
		if (panningCamera || stageView == null || isMouseOverMenuBar())
			return;

		var worldPos = FlxG.mouse.getWorldPosition(camEditor);

		if (FlxG.mouse.justPressed) {
			selectedIndex = findElementAt(worldPos.x, worldPos.y);
			if (selectedIndex >= 0) {
				pushSnapshot();
				var sprite = stageView.elements[selectedIndex];
				draggingElement = true;
				dragOffset.set(worldPos.x - sprite.x, worldPos.y - sprite.y);
			} else {
				draggingElement = false;
			}
		}

		if (draggingElement && FlxG.mouse.pressed && selectedIndex >= 0) {
			var sprite = stageView.elements[selectedIndex];
			var nx = worldPos.x - dragOffset.x;
			var ny = worldPos.y - dragOffset.y;
			if (snapEnabled && gridSnap > 0) {
				nx = Math.round(nx / gridSnap) * gridSnap;
				ny = Math.round(ny / gridSnap) * gridSnap;
			}
			sprite.setPosition(nx, ny);
			syncElementPositionToData(selectedIndex, nx, ny);
			dirty = true;
		}

		if (FlxG.mouse.justReleased)
			draggingElement = false;
	}

	function findElementAt(x:Float, y:Float):Int {
		if (stageView == null)
			return -1;
		var i = stageView.elements.length - 1;
		while (i >= 0) {
			var el = stageView.elements[i];
			if (el != null && el.visible && x >= el.x && x <= el.x + el.width && y >= el.y && y <= el.y + el.height)
				return i;
			i--;
		}
		return -1;
	}

	function updateSelectionBox() {
		if (selectionBox == null || stageView == null || selectedIndex < 0 || selectedIndex >= stageView.elements.length) {
			if (selectionBox != null)
				selectionBox.visible = false;
			return;
		}

		var target = stageView.elements[selectedIndex];
		var w = Std.int(Math.max(8, target.width));
		var h = Std.int(Math.max(8, target.height));
		if (selectionBox.width != w || selectionBox.height != h)
			selectionBox.makeGraphic(w, h, FlxColor.TRANSPARENT);

		flixel.util.FlxSpriteUtil.drawRect(selectionBox, 0, 0, w, h, FlxColor.TRANSPARENT, {thickness: 3, color: FlxColor.LIME});
		selectionBox.setPosition(target.x, target.y);
		selectionBox.visible = true;
	}

	function syncElementPositionToData(index:Int, x:Float, y:Float) {
		var data = stageView?.stageData;
		if (data == null || data.elements == null)
			return;

		var nonCharIndices = getNonCharIndices(data.elements);
		if (index < 0 || index >= nonCharIndices.length)
			return;

		var el:Dynamic = data.elements[nonCharIndices[index]];
		if (el == null)
			return;
		if (el.props == null)
			el.props = {};

		el.props.position = [x, y];
	}

	function pushSnapshot() {
		if (stageView?.stageData == null)
			return;

		undoStack.push({
			json: Json.stringify(stageView.stageData),
			selectedIndex: selectedIndex
		});
		redoStack = [];
	}

	function undo() {
		if (undoStack.length == 0 || stageView?.stageData == null)
			return;

		redoStack.push({
			json: Json.stringify(stageView.stageData),
			selectedIndex: selectedIndex
		});
		var snap = undoStack.pop();
		applySnapshot(snap);
	}

	function redo() {
		if (redoStack.length == 0 || stageView?.stageData == null)
			return;
		undoStack.push({
			json: Json.stringify(stageView.stageData),
			selectedIndex: selectedIndex
		});
		var snap = redoStack.pop();
		applySnapshot(snap);
	}

	function applySnapshot(snap:StageSnapshot) {
		stageView.stageData = Json.parse(snap.json);
		selectedIndex = snap.selectedIndex;
		rebuildStageFromData();
	}

	function rebuildStageFromData() {
		var savedData = stageView.stageData;
		clearStageView();
		stageView = new Stage(curStage);
		stageView.stageData = savedData;

		while (stageView.members.length > 0)
			stageView.members.pop();

		stageView.elements = [];
		stageView.objectMap.clear();
		stageView.charProps.clear();
		stageView.createStage();
		stageView.cameras = [camEditor];
		add(stageView);

		rebuildCharacters();

		selectionBox = new FlxSprite();
		selectionBox.cameras = [camEditor];
		selectionBox.visible = false;
		add(selectionBox);
	}

	function addElement(type:String) {
		var data = stageView?.stageData;
		if (data == null || data.elements == null)
			return;

		pushSnapshot();
		var props:Dynamic = switch (type) {
			case 'solid':
				{
					name: 'solid_${data.elements.length}',
					position: [0.0, 0.0],
					width: 400,
					height: 120,
					color: '#333333',
					scrollFactor: [1.0, 1.0]
				};
			case 'backdrop':
				{
					name: 'backdrop_${data.elements.length}',
					path: '',
					position: [0.0, 0.0],
					scrollFactor: [1.0, 1.0],
					antialiasing: true
				};
			case 'animated':
				{
					name: 'prop_${data.elements.length}',
					path: '',
					position: [0.0, 0.0],
					scale: [1.0, 1.0],
					scrollFactor: [1.0, 1.0],
					antialiasing: true
				};
			default:
				{
					name: 'sprite_${data.elements.length}',
					path: '',
					position: [0.0, 0.0],
					scale: [1.0, 1.0],
					scrollFactor: [1.0, 1.0],
					antialiasing: true
				};
		};

		data.elements.push({
			type: type,
			props: props
		});
		dirty = true;
		rebuildStageFromData();
	}

	function duplicateSelected() {
		if (selectedIndex < 0 || stageView?.stageData == null)
			return;

		pushSnapshot();
		var nonChar = [
			for (e in stageView.stageData.elements)
				if (Std.string(e.type ?? 'sprite') != 'character') e
		];

		if (selectedIndex >= nonChar.length)
			return;

		var copy:Dynamic = Json.parse(Json.stringify(nonChar[selectedIndex]));
		if (copy.props != null) {
			var pos:Array<Dynamic> = copy.props.position;
			var px:Float = (pos != null && pos.length > 0) ? pos[0] : 0.0;
			var py:Float = (pos != null && pos.length > 1) ? pos[1] : 0.0;
			copy.props.position = [px + 32, py + 32];
		}

		stageView.stageData.elements.push(copy);
		dirty = true;
		rebuildStageFromData();
	}

	function deleteSelected() {
		if (selectedIndex < 0 || stageView?.stageData == null)
			return;
		pushSnapshot();
		var nonChar = [
			for (e in stageView.stageData.elements)
				if (Std.string(e.type ?? 'sprite') != 'character') e
		];
		if (selectedIndex >= nonChar.length)
			return;

		stageView.stageData.elements.remove(nonChar[selectedIndex]);
		selectedIndex = -1;
		dirty = true;
		rebuildStageFromData();
	}

	function adjustZIndex(delta:Int) {
		var data = stageView?.stageData;
		if (selectedIndex < 0 || data == null || data.elements == null)
			return;

		var nonCharIndices = getNonCharIndices(data.elements);
		if (selectedIndex >= nonCharIndices.length)
			return;

		var realIndex = nonCharIndices[selectedIndex];
		var targetIndex = realIndex + delta;
		if (targetIndex < 0 || targetIndex >= data.elements.length)
			return;

		pushSnapshot();
		var el = data.elements[realIndex];
		data.elements.splice(realIndex, 1);
		data.elements.insert(targetIndex, el);

		var updatedNonChar = getNonCharIndices(data.elements);
		var newPos = updatedNonChar.indexOf(targetIndex);
		selectedIndex = newPos >= 0 ? newPos : -1;

		dirty = true;
		rebuildStageFromData();
	}

	function getNonCharIndices(elements:Array<Dynamic>):Array<Int> {
		var indices:Array<Int> = [];
		for (i in 0...elements.length) {
			var e = elements[i];
			if (e != null && Std.string(e.type ?? 'sprite') != 'character')
				indices.push(i);
		}
		return indices;
	}

	function toggleHideGF() {
		if (stageView?.stageData == null)
			return;
		pushSnapshot();

		stageView.stageData.hideGF = !(stageView.stageData.hideGF ?? false);
		dirty = true;
		rebuildCharacters();
		syncGFVisibility();
	}

	function syncGFVisibility():Void {
		var hideGF = stageView?.stageData?.hideGF ?? false;
		if (chars == null)
			return;

		var gf = cast(chars.get('gf'), Character);
		if (gf != null) {
			gf.visible = !hideGF;
			gf.active = !hideGF;
		}

		if (stageView != null && stageView.charLayer != null) {
			stageView.charLayer.forEach((obj) -> {
				var c = Std.isOfType(obj, Character) ? cast(obj, Character) : null;
				if (c != null && c.id == 'gf') {
					c.visible = !hideGF;
					c.active = !hideGF;
				}
			});
		}
	}

	function syncCharPositionToData(id:String, x:Float, y:Float):Void {
		var data = stageView?.stageData;
		if (data == null || data.elements == null)
			return;

		for (raw in data.elements) {
			var el:Dynamic = raw;
			if (el != null && Std.string(el.type) == 'character' && Std.string(el.id) == id) {
				el.position = [x, y];
				return;
			}
		}

		data.elements.push({
			type: 'character',
			id: id,
			position: [x, y],
			camPos: [0, 0]
		});
	}

	function getSelectedSprite():Null<FlxSprite> {
		return switch (selectedTarget) {
			case None: null;
			case StageElement(idx):
				(stageView != null && idx >= 0 && idx < stageView.elements.length) ? stageView.elements[idx] : null;
			case CharActor(id):
				chars != null ? cast(chars.get(id), Character) : null;
		};
	}

	function triggerBeatDance() {
		previewBeat += 1;
		chars?.danceAll();
		stageView?.onBeatHit(previewBeat);
	}

	function setZoom(z:Float) {
		camEditor.zoom = Math.max(0.1, Math.min(2.5, z));
	}

	function resetCamera() {
		camEditor.scroll.set(0, 0);
		camEditor.zoom = defaultZoom;
	}

	function newStage() {
		curStage = 'stage';
		selectedIndex = -1;
		undoStack = [];
		redoStack = [];
		dirty = false;
		stageBuild();
	}

	function importStage() {
		stageBuild();
	}

	function saveStage() {
		if (stageView?.stageData == null)
			return;
		var path = '${core.assets.Library.baseFolder}/game/stages/${curStage}/${curStage}.json';
		sys.io.File.saveContent(path, Json.stringify(stageView.stageData, null, ' '));
		dirty = false;
	}

	function leaveEditor() {
		ScriptClass.switchState('MainMenuState');
	}

	override public function destroy() {
		clearStageView();
		dragOffset.put();
		lastMouseScreen.put();
		super.destroy();

		if (core.ui.FPSCounter.instance != null)
			core.ui.FPSCounter.instance.updateVisibility();
	}
}
