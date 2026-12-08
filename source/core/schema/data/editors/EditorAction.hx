package core.schema.data.editors;

typedef EditorAction = {
	var undo:Void->Void;
	var redo:Void->Void;
}