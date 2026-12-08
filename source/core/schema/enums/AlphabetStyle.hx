package core.schema.enums;

enum abstract AlphabetStyle(String) from String to String {
	var Bold = "bold";
	var Normal = "normal";
	var Uppercase = "uppercase";
	var Lowercase = "lowercase";
}