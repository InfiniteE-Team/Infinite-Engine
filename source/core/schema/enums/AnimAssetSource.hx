package core.schema.enums;

enum AnimAssetSource {
	Animate(folderPath:String); // atlas
	Sparrow(imagePath:String, xmlPath:String); // png + xml
	LibGDX(imagePath:String, txtPath:String); // png + txt
	Texture_PACKER(imagePath:String, jsonPath:String); // png + json
	Static_IMAGE(imagePath:String); // png
}
