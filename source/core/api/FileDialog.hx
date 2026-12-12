package core.api;

import sys.io.Process;
import openfl.events.Event;

class FileDialog {
	public static function open(title:String, filter:String, onSelect:String->Void) {
		// the picker blocks, so it runs on a thread; only the main thread touches the game, it picks the result up here -JloorDev
		var result = new sys.thread.Deque<Null<String>>();
		var stage = openfl.Lib.application.window.stage;

		var listener:Event->Void = null;
		listener = function(_) {
			var path = result.pop(false);
			if (path == null)
				return;
			stage.removeEventListener(Event.ENTER_FRAME, listener);
			if (path.length > 0)
				onSelect(path);
		};
		stage.addEventListener(Event.ENTER_FRAME, listener);

		sys.thread.Thread.create(() -> {
			var path:String = null;
			var process:Null<Process> = null;
			// cancelling leaves stdout empty and readLine throws, uncaught on a thread that kills the game -JloorDev
			try {
				#if windows
				final dollar = '\x24';
				final powerShellFilter = StringTools.replace(filter, "'", "''");
				final powerShellTitle = StringTools.replace(title, "'", "''");
				final powerShell = 'Add-Type -AssemblyName System.Windows.Forms; '
					+ '${dollar}f = New-Object System.Windows.Forms.OpenFileDialog; '
					+ '${dollar}f.Title = \'$powerShellTitle\'; '
					+ '${dollar}f.Filter = \'$powerShellFilter\'; '
					+ '[void]${dollar}f.ShowDialog(); '
					+ 'Write-Output ${dollar}f.FileName';

				process = new Process('powershell', ['-Command', powerShell]);
				#elseif mac
				final extList = extractExtensions(filter).map(e -> '"$e"').join(', ');
				final script = extList.length > 0 ? 'POSIX path of (choose file of type {$extList} with prompt "$title")' : 'POSIX path of (choose file with prompt "$title")';

				process = new Process('osascript', ['-e', script]);
				#elseif linux
				var args = ['--file-selection', '--title=$title'];
				var parts = filter.split('|');
				var i = 0;

				while (i + 1 < parts.length) {
					var label = parts[i];
					var patterns = StringTools.replace(parts[i + 1], ';', ' ');
					args.push('--file-filter=$label | $patterns');
					i += 2;
				}

				process = new Process('zenity', args);
				#end
				if (process != null) {
					path = process.stdout.readLine().trim();
					process.close();
				}
			} catch (e:Dynamic) {
				path = null;
			}
			result.add(path ?? '');
		});
	}

	static function extractExtensions(filter:String):Array<String> {
		final exts:Array<String> = [];
		final parts = filter.split("|");
		var i = 1;
		while (i < parts.length) {
			for (pat in parts[i].split(";")) {
				final cleaned = StringTools.replace(pat.trim(), "*.", "").toLowerCase();
				if (cleaned.length > 0 && cleaned != "*" && exts.indexOf(cleaned) == -1) {
					exts.push(cleaned);
				}
			}
			i += 2;
		}
		return exts;
	}
}
