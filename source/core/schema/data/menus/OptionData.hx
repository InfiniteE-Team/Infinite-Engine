package core.schema.data.menus;

import core.schema.enums.OptionType;

typedef OptionData = {
	var name:String;
	var description:String;
	var saveField:String;
	var type:OptionType;
	var ?displayFormat:String;
}