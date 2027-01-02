package;

#if !macro
import flixel.FlxG;
import states.MusicBeatState;
import core.audio.MasterAudio;
import core.assets.Paths;
// utils
import core.system.Console;
import core.schema.data.Point;
import core.util.InfiniteUtil;
import core.schema.data.FormatJson2Obj;
import core.schema.data.FormatJson;
import core.config.SaveData;
import core.EngineData;
// conductor
import core.rhythm.RhythmCore;
// input
import core.input.Controls;
#if FORCE_TOUCH
import core.input.mobile.TouchInput;
#end
import core.api.platforms.DesktopAPI;
#if mobile
import core.api.platforms.MobileAPI;
#end
import core.schema.data.engine.GlobalData.GlobalConfig;
using StringTools;
using Lambda;
#end
