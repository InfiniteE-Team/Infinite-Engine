package core.macro;

import haxe.macro.Compiler;

class ImportsMacro
{
	public static function init()
        for (pack in [
            'foxlite',
            'foxlite.animation',
            'foxlite.animation.data',
            'foxlite.animation.layering',
            'foxlite.color',
            'foxlite.culling',
            'foxlite.environment',
            'foxlite.extras',
            'foxlite.flixel',
            'foxlite.group',
            'foxlite.instancing',
            'foxlite.lights',
            'foxlite.lights.uniform',
            'foxlite.loaders',
            'foxlite.macro',
            'foxlite.material',
            'foxlite.math',
            'foxlite.mesh',
            'foxlite.polyfill',
            'foxlite.post',
            'foxlite.renderer',
            'foxlite.skin',
            'foxlite.sky',
            'foxlite.stencil',
            'foxlite.system',
            'foxlite.texture',

            'funkin.vis',

            'modding.scripting.interfaces',
            
            'funkinIE.game.objects'
        ])
            Compiler.include(pack);
}