import flixel.FlxG;
import states.MusicBeatState;
import core.assets.Paths;
// utils
import utils.Console;
import utils.json.Point;
import utils.InfiniteUtil;
import core.json.FormatJson;
import core.config.SaveData;
// input
import core.input.Controls;
#if FORCE_TOUCH
import core.input.mobile.TouchInput;
#end
import core.api.DesktopAPI;
import core.json.engine.GlobalData.GlobalConfig;
using StringTools;
using Lambda;
