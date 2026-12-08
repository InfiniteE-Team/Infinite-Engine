package core.schema.data.game.objects;

import core.schema.data.extensions.AudioData;
import core.schema.data.extensions.SpriteData.ObjectData;

typedef CountdownData = {
    var countdown:Array<Countdown>;
    var ?soundFolder:String;
}

typedef Countdown = {
    var ?props:ObjectData;
    var ?sound:AudioData;
}