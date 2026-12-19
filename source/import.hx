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
import core.schema.data.FormatJson;
import core.config.SaveData;
// conductor
import core.rhythm.RhythmCore;
// input
import core.input.Controls;
#if FORCE_TOUCH
import core.input.mobile.TouchInput;
#end
#if desktop
import core.api.platforms.DesktopAPI;
#elseif mobile
import core.api.platforms.MobileAPI;
#end
import core.schema.data.engine.GlobalData.GlobalConfig;
using StringTools;
using Lambda;
#end
