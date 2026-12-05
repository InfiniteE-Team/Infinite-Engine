package modding.scripting;

interface PlayStateHooks {
    function call(name:String, args:Array<Dynamic>):Dynamic;
    function callCancellable(name:String, args:Array<Dynamic>):Bool;
}