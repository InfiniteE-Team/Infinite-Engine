package modding.editors;

import haxe.Json;
import core.api.platforms.DesktopAPI;
// visual
import flixel.FlxSprite;
import core.schema.data.game.objects.StageData;
import funkinIE.game.objects.sprites.Stage;
import funkinIE.game.objects.sprites.Character;
import funkinIE.game.controllers.CharacterController;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import flixel.group.FlxGroup;
import core.graphics.Camera;
import modding.scripting.types.ScriptClass;
import flixel.util.FlxDestroyUtil;
// ui
import ui.*;
import modding.editors.ui.MenuBar;

private typedef StageSnapshot = {
	var json:String;
	var selected:SelectTarget;
}

private enum SelectTarget {
	None;
	StageElement(index:Int);
	CharActor(id:String);
}

private typedef LayerUnit = {
	var items:Array<Dynamic>;
	var z:Int;
}

class StageEditor extends MusicBeatState {
	// tabs curselection yep
	static final TAB_CHARS:Int = 0;
	static final TAB_LAYERS:Int = 1;
	static final TAB_OBJECT:Int = 2;
	static final TAB_STAGE:Int = 3;

	static final PANEL_W:Int = 352;
	static final DRAG_THRESHOLD:Float = 2;

	public var defaultZoom:Float = 0.4;
	public var curStage:String = 'stage';

	var camEditor:Camera;
	var camHud:Camera;
	var menuBar:MenuBar;

	var stageView:Stage;

	// chars
	var previewChars:Map<String, Character> = new Map();

	var previewNames:Map<String, String> = new Map();

	var slots:Array<String> = [];

	var panelTabs:SectionTab;
	var panelLayer:FlxGroup;
	var panel:FlxGroup;
	var panelTab:Int = 0;
	var panelDirty:Bool = true;
	var shownSelection:SelectTarget = None;
	var inputs:Array<InputText> = [];

	var lastEdit:String = '';

	var selectionObj:SelectionObj;

	var charArea:FlxSprite = new FlxSprite();
	var selected:SelectTarget = None;

	var dragging:Bool = false;
	var dragMoved:Bool = false;
	var dragStartMouse:FlxPoint = FlxPoint.get();
	var dragStartPos:FlxPoint = FlxPoint.get();
	var dragStartData:FlxPoint = FlxPoint.get();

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
		panelHUD();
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
		buildStageView();

		if (stageView.stageData != null) {
			defaultZoom = stageView.stageData.defaultZoom;
			camEditor.zoom = defaultZoom;
		}
	}

	function buildStageView(?data:StageData) {
		clearStageView();

		stageView = new Stage(curStage, data);
		stageView.cameras = [camEditor];
		add(stageView);

		if (stageView.members.indexOf(stageView.charLayer) < 0)
			stageView.add(stageView.charLayer);

		rebuildCharacters();

		if (selectionObj == null) {
			selectionObj = new SelectionObj();
			selectionObj.cameras = [camEditor];
		}
		add(selectionObj);
	}

	function clearStageView() {
		dragging = false;
		if (selectionObj != null)
			remove(selectionObj, true);
		clearCharacters();
		if (stageView != null) {
			remove(stageView, true);
			stageView.destroy();
			stageView = null;
		}
	}

	function clearCharacters() {
		for (char in previewChars) {
			if (stageView != null && stageView.charLayer != null) {
				for (layer in char.layers)
					stageView.charLayer.remove(layer, true);
				stageView.charLayer.remove(char, true);
			}
			char.destroy();
		}
		previewChars.clear();
	}

	function characterEntries():Array<Dynamic> {
		var list:Array<Dynamic> = cast(stageView?.stageData?.elements ?? []);
		return [for (e in list) if (Std.string(e.type) == 'character' && e.id != null) e];
	}

	function charSlots():Array<String> {
		var ids:Array<String> = [for (e in characterEntries()) Std.string(e.id)];
		var result:Array<String> = [];

		var groups = [
			{names: CharacterController.namesGf, fallback: 'gf'},
			{names: CharacterController.namesOpponent, fallback: 'dad'},
			{names: CharacterController.namesPlayer, fallback: 'bf'}
		];
		for (group in groups)
			result.push(Lambda.find(ids, id -> group.names.contains(id)) ?? group.fallback);

		for (id in ids)
			if (!result.contains(id))
				result.push(id);

		return result;
	}

	function roleOf(id:String):String {
		if (CharacterController.namesPlayer.contains(id))
			return 'bf';
		if (CharacterController.namesOpponent.contains(id))
			return 'dad';
		if (CharacterController.namesGf.contains(id))
			return 'gf';
		return id;
	}

	function characterFor(slot:String):String {
		var name = previewNames.get(slot);
		if (name != null)
			return name;
		if (availableCharacters().contains(slot))
			return slot;
		var role = roleOf(slot);
		return (role == 'bf' || role == 'gf') ? role : 'dad';
	}

	function rebuildCharacters() {
		clearCharacters();
		if (stageView == null)
			return;

		slots = charSlots();
		if (!showChars)
			return;

		var hideGF = stageView.stageData?.hideGF ?? false;

		for (id in slots) {
			var role = roleOf(id);
			if (role == 'gf' && hideGF)
				continue;

			var char = new Character(id, characterFor(id));
			char.isPlayer = role == 'bf' || (role == id && char.characterData?.meta?.isPlayer == true);
			char.indexGroup = stageView.charLayer;
			for (layer in char.layers)
				stageView.charLayer.add(layer);
			stageView.charLayer.add(char);
			previewChars.set(id, char);

			placeCharacter(char, id);
		}
	}

	function placeCharacter(char:Character, id:String) {
		stageView.applyCharProps(char, id, roleOf(id));

		var props = stageView.findCharProps(char, id, roleOf(id));
		if (!previewAnchorFeet && props != null && props.position != null && props.anchorFeet == true && char.layers.length > 0) {
			var body = char.layers[0];
			char.setPosition(char.x + body.width * 0.5, char.y + body.height);
		}
	}

	function availableCharacters():Array<String> {
		return core.assets.Library.listJsonAssets('game/characters');
	}

	function setSlotCharacter(slot:String, name:String) {
		previewNames.set(slot, name);
		rebuildCharacters();
		panelDirty = true;
	}

	function cycleCharacter(id:String, step:Int) {
		var list = availableCharacters();
		if (list.length == 0)
			return;

		var index = list.indexOf(characterFor(id));
		index = index < 0 ? 0 : (index + step + list.length) % list.length;
		setSlotCharacter(id, list[index]);
	}

	function cycleSelectedCharacter(step:Int) {
		switch (selected) {
			case CharActor(id):
				cycleCharacter(id, step);
			default:
		}
	}

	function reloadCharacters(select:SelectTarget) {
		dirty = true;
		lastEdit = '';
		showChars = true;
		buildStageView(stageView.stageData);
		selected = select;
		panelDirty = true;
	}

	function addCharacter(name:String) {
		var data = stageView?.stageData;
		if (data == null || data.elements == null)
			return;

		var id = name;
		var n = 2;
		while (slots.contains(id))
			id = '$name${n++}';

		var reference:Dynamic = Lambda.find(characterEntries(), e -> roleOf(e.id) == 'dad');
		var pos:Array<Float> = InfiniteUtil.floats(reference?.position, 0, 0);

		pushSnapshot();
		var entry:Dynamic = {
			type: 'character',
			id: id,
			position: [pos[0] + 64, pos[1]],
			camPos: [0, 0],
			anchorFeet: reference?.anchorFeet == true
		};
		data.elements.push(entry);
		previewNames.set(id, name);
		reloadCharacters(CharActor(id));
	}

	function removeCharacter(id:String) {
		var entry:Dynamic = Lambda.find(characterEntries(), e -> e.id == id);
		if (entry == null) {
			notify('"$id" has no entry in this stage');
			return;
		}
		pushSnapshot();
		stageView.stageData.elements.remove(entry);
		previewNames.remove(id);
		reloadCharacters(None);
	}

	// the id is what a chart or character uses to find its spot
	function renameCharacter(id:String, newId:String) {
		newId = StringTools.trim(newId);
		if (newId == '' || newId == id)
			return;
		if (slots.contains(newId)) {
			notify('"$newId" already exists');
			return;
		}
		pushSnapshot();
		var name = characterFor(id);
		charEntry(previewChars.get(id), id).id = newId;
		previewNames.remove(id);
		previewNames.set(newId, name);
		reloadCharacters(CharActor(newId));
	}

	function panelHUD() {
		var px = FlxG.width - PANEL_W - 8;
		var py = MenuBar.HEIGHT + 8;

		panelLayer = new FlxGroup();
		add(panelLayer);

		var back = new Tab(px, py, PANEL_W, 520);
		back.cameras = [camHud];
		panelLayer.add(back);

		panelTabs = new SectionTab(px + 20, py + 15, PANEL_W - 40, 0.3, [{label: 'CHARS'}, {label: 'LAYERS'}, {label: 'OBJECT'}, {label: 'STAGE'}], camHud,
			(index) -> {
				panelTab = index;
				panelDirty = true;
			});
		panelTabs.cameras = [camHud];
		panelLayer.add(panelTabs);

		panel = new FlxGroup();
		panelLayer.add(panel);
	}

	function openTab(index:Int) {
		panelTabs.selectTab(index);
		panelTab = index;
		panelDirty = true;
	}

	function refreshPanel() {
		panelDirty = false;
		shownSelection = selected;
		lastEdit = '';
		inputs = [];

		for (member in panel.members)
			if (member != null)
				member.destroy();
		panel.clear();

		if (stageView?.stageData == null)
			return;

		var x = FlxG.width - PANEL_W + 12.0;
		var y = MenuBar.HEIGHT + 80.0;

		if (panelTab == TAB_CHARS)
			buildCharPanel(x, y);
		else if (panelTab == TAB_LAYERS)
			buildLayersPanel(x, y);
		else if (panelTab == TAB_OBJECT)
			buildObjectPanel(x, y);
		else
			buildStagePanel(x, y);
	}

	function label(x:Float, y:Float, text:String) {
		var t = new flixel.text.FlxText(x, y, 0, text);
		t.setFormat(Paths.font('Funkin.otf'), 14, FlxColor.WHITE, LEFT);
		t.cameras = [camHud];
		panel.add(t);
	}

	function stepper(x:Float, y:Float, name:String, value:Float, step:Float, decimals:Int, onChange:Float->Void, min:Float = -99999, max:Float = 99999) {
		label(x, y, name);
		var s = new NumberStepper(x + 52, y, value, step, camHud, onChange, decimals, min, max);
		s.cameras = [camHud];
		panel.add(s);
	}

	function field(x:Float, y:Float, name:String, value:String, onEnter:String->Void) {
		label(x, y, '$name (Enter)');
		var widget = new InputText(x, y + 18, 0.6, 10, FlxColor.BLACK, '');
		widget.text = value;
		widget.cameras = [camHud];
		widget.onEnter.add(onEnter);
		panel.add(widget);
		inputs.push(widget);
	}

	function check(x:Float, y:Float, name:String, value:Bool, onChange:Bool->Void) {
		var box = new CheckBox(x, y, name, value, camHud, onChange);
		box.cameras = [camHud];
		panel.add(box);
	}

	function button(x:Float, y:Float, name:String, onClick:Void->Void) {
		var b = new Button(x, y, name, onClick, camHud, 110, 25.9);
		b.cameras = [camHud];
		panel.add(b);
	}

	function dropdown(y:Float, current:String, options:Array<String>, onSelect:String->Void) {
		var dd = new DropDown(FlxG.width - PANEL_W + 12, y, current, options, onSelect, camHud);
		dd.cameras = [camHud];
		panel.add(dd);
	}

	function isTyping():Bool {
		return Lambda.exists(inputs, i -> i.hasFocus);
	}

	function notify(message:String) {
		menuBar?.setRightText(message);
		Console.log('StageEditor: $message', true);
	}

	function buildCharPanel(x:Float, y:Float) {
		var list = availableCharacters();

		label(x, y + 290, 'Add character:');
		dropdown(y + 310, 'choose...', list, addCharacter);

		switch (selected) {
			case CharActor(id):
				var entry:Dynamic = stageView.findCharProps(previewChars.get(id), id, roleOf(id));
				var pos:Array<Float> = InfiniteUtil.floats(entry?.position, 0, 0);
				var cam:Array<Float> = InfiniteUtil.floats(entry?.camPos, 0, 0);

				field(x, y, 'Slot id', id, v -> renameCharacter(id, v));
				stepper(x, y + 55, 'X:', pos[0], 5, 0, v -> setCharPosition(id, 0, v));
				stepper(x + 165, y + 55, 'Y:', pos[1], 5, 0, v -> setCharPosition(id, 1, v));
				stepper(x, y + 80, 'Cam X:', cam[0], 5, 0, v -> setCharCamera(id, 0, v));
				stepper(x + 165, y + 80, 'Cam Y:', cam[1], 5, 0, v -> setCharCamera(id, 1, v));
				stepper(x, y + 105, 'Alpha:', entry?.alpha ?? 1.0, 0.1, 1, v -> setCharField(id, 'alpha', v), 0, 1);
				check(x, y + 135, 'Anchor feet', entry?.anchorFeet == true, v -> setCharField(id, 'anchorFeet', v));
				button(x, y + 170, 'Remove', () -> removeCharacter(id));

				label(x, y + 215, 'Preview as:');
				dropdown(y + 235, characterFor(id), list, name -> setSlotCharacter(id, name));
			default:
				label(x, y, 'Click a character to edit it,\nor pick one below to add it.\n\nSlots: ${slots.join(', ')}');
		}
	}

	function buildLayersPanel(x:Float, y:Float) {
		label(x, y, 'wip');
	}

	function buildObjectPanel(x:Float, y:Float) {
		var element:Dynamic = selectedElement();

		button(x, y + 370, 'Import image', importImage);
		if (element == null) {
			label(x, y, 'Click an object to edit it,\nor import an image to add one.');
			button(x + 125, y + 370, 'Add solid', () -> addElement('solid'));
			return;
		}

		var props:Dynamic = element.props ?? {};
		var type = Std.string(element.type ?? 'sprite');
		var solid = type == 'solid' || type == 'graphic';
		var pos:Array<Float> = InfiniteUtil.floats(props.position, 0, 0);
		var scale:Array<Float> = InfiniteUtil.floats(props.scale, 1, 1);
		var scroll:Array<Float> = InfiniteUtil.floats(props.scrollFactor, 1, 1);

		field(x, y, 'Name', props.name ?? '', v -> setProp('name', v));
		if (solid)
			field(x, y + 50, 'Color', props.color ?? '#FFFFFF', v -> setProp('color', v));
		else
			field(x, y + 50, 'Path', props.path ?? '', v -> setProp('path', v));

		stepper(x, y + 110, 'X:', pos[0], 5, 0, v -> setPair('position', 0, v, 0));
		stepper(x + 165, y + 110, 'Y:', pos[1], 5, 0, v -> setPair('position', 1, v, 0));

		if (solid) {
			stepper(x, y + 140, 'Width:', props.width ?? 100, 10, 0, v -> setProp('width', Std.int(v)), 1);
			stepper(x + 165, y + 140, 'Height:', props.height ?? 100, 10, 0, v -> setProp('height', Std.int(v)), 1);
		} else {
			stepper(x, y + 140, 'ScaleX:', scale[0], 0.05, 2, v -> setPair('scale', 0, v, 1), 0.05, 20);
			stepper(x + 165, y + 140, 'ScaleY:', scale.length > 1 ? scale[1] : scale[0], 0.05, 2, v -> setPair('scale', 1, v, 1), 0.05, 20);
		}

		stepper(x, y + 170, 'ScrollX:', scroll[0], 0.05, 2, v -> setPair('scrollFactor', 0, v, 1), 0, 5);
		stepper(x + 165, y + 170, 'ScrollY:', scroll[1], 0.05, 2, v -> setPair('scrollFactor', 1, v, 1), 0, 5);
		stepper(x, y + 200, 'Alpha:', props.alpha ?? 1.0, 0.1, 1, v -> setProp('alpha', v), 0, 1);

		check(x, y + 230, 'FlipX', props.flipX == true, v -> setProp('flipX', v));
		check(x + 110, y + 230, 'FlipY', props.flipY == true, v -> setProp('flipY', v));
		check(x + 220, y + 230, 'Smooth', props.antialiasing != false, v -> setProp('antialiasing', v));

		button(x, y + 270, 'Forward', () -> moveLayer(1));
		button(x + 125, y + 270, 'Backward', () -> moveLayer(-1));
		button(x, y + 305, 'Duplicate', duplicateSelected);
		button(x + 125, y + 305, 'Delete', deleteSelected);
	}

	function buildStagePanel(x:Float, y:Float) {
		field(x, y, 'Stage file name', curStage, renameStage);
		stepper(x, y + 60, 'Zoom:', stageView.stageData.defaultZoom ?? defaultZoom, 0.05, 2, setDefaultZoom, 0.1, 2.5);
		check(x, y + 90, 'Hide GF', stageView.stageData.hideGF == true, _ -> toggleHideGF());
		button(x, y + 125, 'New', newStage);
		button(x + 125, y + 125, 'Save', saveStage);

		label(x, y + 180, 'Open stage:');
		dropdown(y + 200, curStage, core.assets.Library.listJsonAssets('game/stages'), openStage);
	}

	function beginEdit(key:String) {
		if (lastEdit != key)
			pushSnapshot();
		lastEdit = key;
		dirty = true;
	}

	function setCharPosition(id:String, axis:Int, value:Float) {
		var char = previewChars.get(id);
		if (char == null)
			return;
		beginEdit('$id.position');
		var entry = charEntry(char, id);
		var pos = entry.position ?? [0.0, 0.0];

		var delta = value - pos[axis];
		pos[axis] = value;
		entry.position = pos;
		char.setPosition(char.x + (axis == 0 ? delta : 0), char.y + (axis == 1 ? delta : 0));
	}

	function setCharCamera(id:String, axis:Int, value:Float) {
		var char = previewChars.get(id);
		if (char == null)
			return;
		beginEdit('$id.camPos');
		var entry = charEntry(char, id);
		var cam = entry.camPos ?? [0.0, 0.0];
		cam[axis] = value;
		entry.camPos = cam;
	}

	function setCharField(id:String, name:String, value:Dynamic) {
		var char = previewChars.get(id);
		if (char == null)
			return;
		beginEdit('$id.$name');
		Reflect.setField(charEntry(char, id), name, value);
		rebuildCharacters();
	}

	function setProp(name:String, value:Dynamic) {
		var element:Dynamic = selectedElement();
		if (element == null)
			return;
		beginEdit('object.$name');
		if (element.props == null)
			element.props = {};
		Reflect.setField(element.props, name, value);

		var edit = lastEdit;
		refresh(element);
		lastEdit = edit;
	}

	function setPair(name:String, axis:Int, value:Float, fallback:Float) {
		var element:Dynamic = selectedElement();
		if (element == null)
			return;
		var current:Array<Float> = element.props == null ? null : Reflect.field(element.props, name);
		var pair:Array<Float> = current == null ? [fallback, fallback] : current.copy();
		if (pair.length < 2)
			pair.push(pair[0]);
		pair[axis] = value;
		setProp(name, pair);
	}

	function setDefaultZoom(value:Float) {
		beginEdit('stage.zoom');
		stageView.stageData.defaultZoom = value;
		defaultZoom = value;
		camEditor.zoom = value;
	}

	function importImage() {
		core.assets.AssetImporter.pick(paths -> {
			if (stageView == null)
				return;

			var baseName:String;
			try {
				baseName = core.assets.AssetImporter.copyFiles(paths, 'game/stages/$curStage').name;
			} catch (e:Dynamic) {
				notify('Import failed: $e');
				return;
			}

			var assetPath = '$curStage/$baseName';
			var element:Dynamic = selectedElement();
			if (element != null && element.props?.path != null) {
				lastEdit = '';
				setProp('path', assetPath);
			} else {
				pushSnapshot();
				insertElement({
					type: 'sprite',
					props: {
						name: baseName,
						path: assetPath,
						position: [0.0, 0.0],
						scale: [1.0, 1.0],
						scrollFactor: [1.0, 1.0],
						antialiasing: true
					}
				});
			}
			panelDirty = true;
		});
	}

	function renameStage(name:String) {
		name = StringTools.trim(name);
		if (name == '' || name == curStage)
			return;
		if (core.assets.Library.listJsonAssets('game/stages').contains(name)) {
			notify('Stage "$name" already exists');
			panelDirty = true;
			return;
		}
		curStage = name;
		stageView.stageData.name = name;
		dirty = true;
		notify('Save to create "$name". Images stay in their old folder.');
	}

	function openStage(name:String) {
		if (dirty) {
			notify('Save first (or undo) before opening another stage');
			panelDirty = true;
			return;
		}
		curStage = name;
		previewNames.clear();
		resetHistory();
		stageBuild();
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
					item('Open Stage...', '${DesktopAPI.commandKey}+O', importStage),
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
					item('Bring Forward', '] / PgUp', () -> moveLayer(1)),
					item('Send Backward', '[ / PgDn', () -> moveLayer(-1)),
					line,
					item('Toggle hideGF', null, toggleHideGF, () -> stageView?.stageData?.hideGF ?? false),
					item('Zoom In', '=', () -> setZoom(camEditor.zoom + 0.1)),
					item('Zoom Out', '-', () -> setZoom(camEditor.zoom - 0.1))
				]
			},
			{
				title: 'Characters',
				items: () -> {
					var items = [item('Add / edit...', null, () -> openTab(TAB_CHARS)), line];
					for (slot in slots)
						items.push(item('$slot: ${characterFor(slot)} (next)', null, () -> cycleCharacter(slot, 1)));
					items.push(line);
					items.push(item('Selected: previous', ',', () -> cycleSelectedCharacter(-1)));
					items.push(item('Selected: next', '.', () -> cycleSelectedCharacter(1)));
					return items;
				}
			},
			{
				title: 'View',
				items: () -> [
					item('Grid Snap (${gridSnap}px)', 'G', () -> snapEnabled = !snapEnabled, () -> snapEnabled),
					item('Characters', null, toggleCharacters, () -> showChars),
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
		if (panelDirty || !Type.enumEq(shownSelection, selected))
			refreshPanel();

		panelLayer.active = menuBar == null || !menuBar.isOpen;
		var typing = isTyping();

		super.update(elapsed);
		panelTabs.handleInput();

		if (!typing) {
			handleShortcuts();
			moveCamera(elapsed);
		}
		var menuBlocking = handleMenuBar();
		var overPanel = FlxG.mouse.getViewPosition(camHud).x >= FlxG.width - PANEL_W - 8;

		if (!menuBlocking && !overPanel) {
			handleCameraControls();
			handleSelectionAndDrag();
		}
		if (FlxG.mouse.justReleased) {
			if (dragging && dragMoved)
				panelDirty = true;
			dragging = false;
			panningCamera = false;
		}

		updateSelection();

		if (!typing && Controls.BACK)
			leaveEditor();
	}

	function handleShortcuts() {
		#if desktop
		if (DesktopAPI.ctrl) {
			if (FlxG.keys.justPressed.Z) {
				if (FlxG.keys.pressed.SHIFT)
					redo()
				else
					undo();
			} else if (FlxG.keys.justPressed.Y)
				redo();
			else if (FlxG.keys.justPressed.S)
				saveStage();
			else if (FlxG.keys.justPressed.D)
				duplicateSelected();
			else if (FlxG.keys.justPressed.N)
				newStage();
			else if (FlxG.keys.justPressed.O)
				importStage();
			return;
		}
		#end

		if (FlxG.keys.justPressed.RBRACKET || FlxG.keys.justPressed.PAGEUP)
			moveLayer(1);
		else if (FlxG.keys.justPressed.LBRACKET || FlxG.keys.justPressed.PAGEDOWN)
			moveLayer(-1);
		else if (FlxG.keys.justPressed.DELETE)
			deleteSelected();
		else if (FlxG.keys.justPressed.COMMA)
			cycleSelectedCharacter(-1);
		else if (FlxG.keys.justPressed.PERIOD)
			cycleSelectedCharacter(1);
		else if (FlxG.keys.justPressed.G)
			snapEnabled = !snapEnabled;
		else if (FlxG.keys.justPressed.R)
			resetCamera();
		else if (FlxG.keys.justPressed.B)
			triggerBeatDance();
		else if (FlxG.keys.justPressed.PLUS)
			setZoom(camEditor.zoom + 0.1);
		else if (FlxG.keys.justPressed.MINUS)
			setZoom(camEditor.zoom - 0.1);
	}

	function moveCamera(elapsed:Float) {
		var speedShift:Float = FlxG.keys.pressed.SHIFT ? 2.0 : 1.0;
		var speed:Float = 600 * speedShift * elapsed;
		var dx:Float = 0;
		var dy:Float = 0;

		if (Controls.UI_LEFT)
			dx -= 1;
		if (Controls.UI_RIGHT)
			dx += 1;
		if (Controls.UI_UP)
			dy -= 1;
		if (Controls.UI_DOWN)
			dy += 1;

		if (dx != 0 && dy != 0) {
			var invSqrt2 = 1 / Math.sqrt(2);
			dx *= invSqrt2;
			dy *= invSqrt2;
		}

		camEditor.scroll.x += dx * speed;
		camEditor.scroll.y += dy * speed;
	}

	function handleCameraControls() {
		if (FlxG.mouse.wheel != 0)
			setZoom(camEditor.zoom + FlxG.mouse.wheel * 0.05);

		var wantsPan = FlxG.mouse.pressedMiddle || (FlxG.keys.pressed.SPACE && FlxG.mouse.pressed);
		if (wantsPan && !panningCamera && !dragging) {
			panningCamera = true;
			lastMouseScreen.set(FlxG.mouse.screenX, FlxG.mouse.screenY);
		} else if (!wantsPan && !FlxG.mouse.pressed) {
			panningCamera = false;
		}

		if (panningCamera && FlxG.mouse.pressed) {
			var dx = (FlxG.mouse.screenX - lastMouseScreen.x) / camEditor.zoom;
			var dy = (FlxG.mouse.screenY - lastMouseScreen.y) / camEditor.zoom;
			camEditor.scroll.x -= dx;
			camEditor.scroll.y -= dy;
			lastMouseScreen.set(FlxG.mouse.screenX, FlxG.mouse.screenY);
		}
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
		if (panningCamera || stageView == null)
			return;

		var mouse = FlxG.mouse.getWorldPosition(camEditor);

		if (FlxG.mouse.justPressed) {
			selected = findTargetAt(mouse.x, mouse.y);
			if (selected.match(None) && !FlxG.keys.pressed.SPACE) {
				panningCamera = true;
				lastMouseScreen.set(FlxG.mouse.screenX, FlxG.mouse.screenY);
			} else {
				startDrag(mouse);
			}
		} else if (dragging && FlxG.mouse.pressed) {
			updateDrag(mouse);
		}

		mouse.put();
	}

	function findTargetAt(x:Float, y:Float):SelectTarget {
		if (!FlxG.keys.pressed.ALT) {
			var j = slots.length - 1;
			while (j >= 0) {
				var id = slots[j--];
				var char = previewChars.get(id);
				if (char != null && char.layers.length > 0 && overlaps(boundsOf(char), x, y))
					return CharActor(id);
			}
		}

		// objects front to back, in draw order
		var i = stageView.members.length - 1;
		while (i >= 0) {
			var member:Dynamic = stageView.members[i--];
			var index = member == null ? -1 : stageView.elements.indexOf(member);
			if (index >= 0 && overlaps(stageView.elements[index], x, y))
				return StageElement(index);
		}
		return None;
	}

	function overlaps(sprite:FlxSprite, x:Float, y:Float):Bool {
		if (sprite == null || !sprite.visible)
			return false;

		var px = x - camEditor.scroll.x * (1 - sprite.scrollFactor.x);
		var py = y - camEditor.scroll.y * (1 - sprite.scrollFactor.y);
		return px >= sprite.x && px <= sprite.x + sprite.width && py >= sprite.y && py <= sprite.y + sprite.height;
	}

	function startDrag(mouse:FlxPoint) {
		dragging = false;
		dragMoved = false;

		switch (selected) {
			case None:
				return;
			case StageElement(index):
				var sprite = stageView.elements[index];
				dragStartPos.set(sprite.x, sprite.y);
			case CharActor(id):
				var char = previewChars.get(id);
				var props = stageView.findCharProps(char, id, roleOf(id));
				var pos = props?.position;
				dragStartPos.set(char.x, char.y);
				dragStartData.set(pos != null ? pos[0] : 0, pos != null ? pos[1] : 0);
		}

		dragStartMouse.set(mouse.x, mouse.y);
		dragging = true;
	}

	function updateDrag(mouse:FlxPoint) {
		var dx = mouse.x - dragStartMouse.x;
		var dy = mouse.y - dragStartMouse.y;

		if (!dragMoved) {
			if (Math.abs(dx) + Math.abs(dy) < DRAG_THRESHOLD)
				return;
			pushSnapshot();
			dragMoved = true;
			dirty = true;
		}

		switch (selected) {
			case None:
			case StageElement(index):
				var nx = snap(dragStartPos.x + dx);
				var ny = snap(dragStartPos.y + dy);
				stageView.elements[index].setPosition(nx, ny);

				var element = stageView.elementData[index];
				if (element.props == null)
					element.props = cast {};
				element.props.position = [nx, ny];
			case CharActor(id):
				var nx = snap(dragStartData.x + dx);
				var ny = snap(dragStartData.y + dy);
				var char = previewChars.get(id);
				charEntry(char, id).position = [nx, ny];
				char.setPosition(dragStartPos.x + nx - dragStartData.x, dragStartPos.y + ny - dragStartData.y);
		}
	}

	function snap(value:Float):Float {
		return (snapEnabled && gridSnap > 0) ? Math.round(value / gridSnap) * gridSnap : value;
	}

	function charEntry(char:Character, id:String) {
		var entry = stageView.findCharProps(char, id, roleOf(id));
		if (entry == null) {
			entry = {
				type: 'character',
				id: id,
				position: [0, 0],
				camPos: [0, 0]
			};
			stageView.stageData.elements.push(entry);
			stageView.charProps.set(id, entry);
		}
		return entry;
	}

	function boundsOf(char:Character):FlxSprite {
		var first = char.layers[0];
		var left = first.x;
		var top = first.y;
		var right = first.x + first.width;
		var bottom = first.y + first.height;

		for (layer in char.layers) {
			if (!layer.visible)
				continue;
			left = Math.min(left, layer.x);
			top = Math.min(top, layer.y);
			right = Math.max(right, layer.x + layer.width);
			bottom = Math.max(bottom, layer.y + layer.height);
		}

		charArea.setPosition(left, top);
		charArea.width = right - left;
		charArea.height = bottom - top;
		charArea.scrollFactor.set(first.scrollFactor.x, first.scrollFactor.y);
		return charArea;
	}

	function selectedSprite():Null<FlxSprite> {
		if (stageView == null)
			return null;

		return switch (selected) {
			case None: null;
			case StageElement(index): stageView.elements[index];
			case CharActor(id):
				var char = previewChars.get(id);
				(char != null && char.layers.length > 0) ? boundsOf(char) : null;
		};
	}

	function updateSelection() {
		if (selectionObj == null)
			return;

		var target = selectedSprite();
		if (target != null)
			selectionObj.scrollFactor.set(target.scrollFactor.x, target.scrollFactor.y);
		selectionObj.trackSprite(target);
	}

	function takeSnapshot():StageSnapshot {
		return {json: Json.stringify(stageView.stageData), selected: selected};
	}

	function pushSnapshot() {
		if (stageView?.stageData == null)
			return;

		undoStack.push(takeSnapshot());
		redoStack = [];
		lastEdit = '';
	}

	function undo() {
		if (undoStack.length == 0 || stageView?.stageData == null)
			return;

		redoStack.push(takeSnapshot());
		applySnapshot(undoStack.pop());
	}

	function redo() {
		if (redoStack.length == 0 || stageView?.stageData == null)
			return;

		undoStack.push(takeSnapshot());
		applySnapshot(redoStack.pop());
	}

	function applySnapshot(snapshot:StageSnapshot) {
		selected = snapshot.selected;
		dirty = true;
		buildStageView(Json.parse(snapshot.json));
		lastEdit = '';
		panelDirty = true;
	}

	function refresh(?keep:Dynamic) {
		dirty = true;
		buildStageView(stageView.stageData);

		var index = keep == null ? -1 : stageView.elementData.indexOf(keep);
		selected = index >= 0 ? StageElement(index) : None;
	}

	function selectedElement():Dynamic {
		return switch (selected) {
			case StageElement(index): stageView?.elementData[index];
			default: null;
		};
	}

	// same rule Stage uses to decide whether to sort by zIndex
	function usesZIndex():Bool {
		#if V_SLICE_SUPPORT
		return Lambda.exists(stageView.stageData.elements, e -> e.zIndex != null);
		#else
		return false;
		#end
	}

	function layerUnits():Array<LayerUnit> {
		var units:Array<LayerUnit> = [];
		var chars:Null<LayerUnit> = null;

		for (raw in stageView.stageData.elements) {
			var e:Dynamic = raw;
			var z:Int = e.zIndex ?? 0;

			if (Std.string(e.type ?? 'sprite') == 'character') {
				if (chars == null) {
					chars = {items: [], z: z};
					units.push(chars);
				}
				chars.items.push(e);
				if (z > chars.z)
					chars.z = z;
			} else if (stageView.elementData.indexOf(e) >= 0)
				units.push({items: [e], z: z});
		}

		if (usesZIndex())
			haxe.ds.ArraySort.sort(units, (a, b) -> a.z - b.z);

		return units;
	}

	function moveLayer(delta:Int) {
		var element:Dynamic = selectedElement();
		if (element == null)
			return;

		var units = layerUnits();
		var from = -1;
		for (i in 0...units.length)
			if (units[i].items[0] == element)
				from = i;

		var to = from + delta;
		if (from < 0 || to < 0 || to >= units.length)
			return;

		pushSnapshot();
		var list:Array<Dynamic> = cast stageView.stageData.elements;
		var neighbor = units[to];
		list.remove(element);

		if (neighbor.items.length > 1) {
			var at = list.indexOf(neighbor.items[0]);
			for (c in neighbor.items)
				list.remove(c);
			for (i in 0...neighbor.items.length)
				list.insert(at + i, neighbor.items[i]);
		}

		var zSorted = usesZIndex() || element.zIndex != null;
		var index = delta > 0 ? list.indexOf(neighbor.items[neighbor.items.length - 1]) + 1 : list.indexOf(neighbor.items[0]);
		list.insert(index, element);

		if (zSorted)
			element.zIndex = neighbor.z;

		refresh(element);
	}

	function insertElement(element:Dynamic) {
		if (usesZIndex()) {
			var top = 0;
			for (unit in layerUnits())
				if (unit.z > top)
					top = unit.z;
			element.zIndex = top + 10;
		}
		stageView.stageData.elements.push(element);
		refresh(element);
	}

	function addElement(type:String) {
		var data = stageView?.stageData;
		if (data == null || data.elements == null)
			return;

		var name = '${type}_${data.elements.length}';
		var props:Dynamic = {name: name, position: [0.0, 0.0], scrollFactor: [1.0, 1.0]};

		if (type == 'solid') {
			props.width = 400;
			props.height = 120;
			props.color = '#333333';
		} else {
			props.path = '';
			props.antialiasing = true;
			if (type != 'backdrop')
				props.scale = [1.0, 1.0];
		}

		pushSnapshot();
		insertElement({type: type, props: props});
	}

	function duplicateSelected() {
		var element:Dynamic = selectedElement();
		if (element == null)
			return;

		var copy:Dynamic = Json.parse(Json.stringify(element));
		if (copy.props != null) {
			var pos:Array<Float> = copy.props.position;
			var px:Float = (pos != null && pos.length > 0) ? pos[0] : 0;
			var py:Float = (pos != null && pos.length > 1) ? pos[1] : 0;
			copy.props.position = [px + 32, py + 32];
		}

		pushSnapshot();
		insertElement(copy);
	}

	function deleteSelected() {
		var element:Dynamic = selectedElement();
		if (element == null)
			return;

		pushSnapshot();
		stageView.stageData.elements.remove(element);
		refresh();
	}

	function toggleHideGF() {
		if (stageView?.stageData == null)
			return;
		pushSnapshot();

		stageView.stageData.hideGF = !(stageView.stageData.hideGF ?? false);
		stageView.hideGF = stageView.stageData.hideGF;
		dirty = true;
		switch (selected) {
			case CharActor(id):
				if (stageView.hideGF && roleOf(id) == 'gf')
					selected = None;
			default:
		}
		panelDirty = true;
		rebuildCharacters();
	}

	function toggleCharacters() {
		showChars = !showChars;
		if (!showChars && selected.match(CharActor(_)))
			selected = None;
		rebuildCharacters();
	}

	function triggerBeatDance() {
		previewBeat += 1;
		for (char in previewChars)
			char.dance();
		stageView?.onBeatHit(previewBeat);
	}

	function setZoom(z:Float) {
		camEditor.zoom = Math.max(0.1, Math.min(2.5, z));
	}

	function resetCamera() {
		camEditor.scroll.set(0, 0);
		camEditor.zoom = defaultZoom;
	}

	// a blank stage with the same character spots, under a name that is not taken
	function newStage() {
		if (dirty) {
			notify('Save first (or undo) before making a new stage');
			return;
		}
		var taken = core.assets.Library.listJsonAssets('game/stages');
		var name = 'new-stage';
		var n = 2;
		while (taken.contains(name))
			name = 'new-stage-${n++}';

		var elements:Array<Dynamic> = [for (e in characterEntries()) Json.parse(Json.stringify(e))];
		if (elements.length == 0)
			for (id in ['gf', 'dad', 'bf'])
				elements.push({
					type: 'character',
					id: id,
					position: [0, 0],
					camPos: [0, 0]
				});

		var data:Dynamic = {name: name, defaultZoom: defaultZoom, elements: elements};
		curStage = name;
		resetHistory();
		dirty = true;
		buildStageView(data);
		openTab(TAB_STAGE);
	}

	function importStage() {
		openTab(TAB_STAGE);
	}

	function resetHistory() {
		selected = None;
		undoStack = [];
		redoStack = [];
		dirty = false;
		lastEdit = '';
		panelDirty = true;
	}

	function saveStage() {
		if (stageView?.stageData == null)
			return;

		final path = FormatJson.saveText('game/stages/$curStage/$curStage.json', Json.stringify(stageView.stageData, null, ' '));

		dirty = false;
		notify('Saved: $path');
	}

	function leaveEditor()
		MusicBeatState.switchState(() -> new DebugMenu());

	override public function destroy() {
		clearStageView();
		selectionObj = FlxDestroyUtil.destroy(selectionObj);
		charArea = FlxDestroyUtil.destroy(charArea);
		dragStartMouse.put();
		dragStartPos.put();
		dragStartData.put();
		lastMouseScreen.put();
		super.destroy();

		if (core.ui.FPSCounter.instance != null)
			core.ui.FPSCounter.instance.updateVisibility();
	}
}
