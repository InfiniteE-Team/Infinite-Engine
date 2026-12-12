package core.util;

/**
 * Retrieves the RAM usage values ​​for the process.
 * Code is inspired by V-Slice.
 */
@:cppFileCode('
#if defined(HX_WINDOWS)
#include <windows.h>
#include <psapi.h>
#elif defined(HX_MACOS)
#include <mach/mach.h>
#endif
')
@:nullSafety
class MemoryUtil {
	public static var IMPLEMENTED_TASK:Bool = true;

	/**
	 * @return The current task memory for the game process.
	 */
	public static function getTaskMemory():Float {
		var memUsage:Float = 0.0;

		#if windows
		untyped __cpp__('
			PROCESS_MEMORY_COUNTERS pmc;
			if (GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof(pmc))) {
				{0} = (double)pmc.WorkingSetSize;
			}
		', memUsage);
		#elseif mac
		untyped __cpp__('
			mach_task_basic_info_data_t info;
			mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
			if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &count) == KERN_SUCCESS) {
				{0} = (double)info.resident_size;
			}
		', memUsage);
		#elseif (linux || android)
		var input:Null<sys.io.FileInput> = null;
		try {
			input = sys.io.File.read('/proc/self/status', false);
			final regex:EReg = ~/^VmRSS:\s+(\d+)\s+kB/;

			while (!input.eof()) {
				final line:String = input.readLine();
				if (regex.match(line)) {
					final kb:Float = Std.parseFloat(regex.matched(1));
					if (!Math.isNaN(kb))
						memUsage = kb * 1024.0;
					break;
				}
			}
		} catch (e:Dynamic) {}

		if (input != null) {
			try {
				input.close();
			} catch (_:Dynamic) {}
		}
		#else
		IMPLEMENTED_TASK = false;
		#end

		return memUsage;
	}

	/**
	 * @return The current GC memory for the game process.
	 */
	public static function getGCMemory():Float
		return openfl.system.System.totalMemoryNumber;
}
