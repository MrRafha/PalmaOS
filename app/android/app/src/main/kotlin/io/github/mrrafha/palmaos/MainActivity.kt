package io.github.mrrafha.palmaos

import android.view.KeyEvent
import android.view.WindowManager
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Canal "palmaos/oculos" para o modo óculos:
 * - Dart → Android: `ativar(bool)` liga/desliga tela sempre ligada e brilho máximo,
 *   e passa a interceptar os botões de volume;
 * - Android → Dart: `volume` quando um botão de volume é apertado com o modo
 *   ativo (saída de emergência, já que dentro do VR Box não dá para tocar na tela).
 */
class MainActivity : FlutterActivity() {
    private var canal: MethodChannel? = null
    private var modoOculos = false
    private var cameraNativa: PalmaCameraPlugin? = null

    @OptIn(ExperimentalCamera2Interop::class)
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        cameraNativa = PalmaCameraPlugin(
            this,
            this,
            flutterEngine.dartExecutor.binaryMessenger,
            flutterEngine.renderer,
        )
        canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "palmaos/oculos").apply {
            setMethodCallHandler { chamada, resultado ->
                when (chamada.method) {
                    "ativar" -> {
                        ativar(chamada.arguments as? Boolean ?: false)
                        resultado.success(null)
                    }
                    else -> resultado.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        cameraNativa?.liberar()
        cameraNativa = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun ativar(ligado: Boolean) {
        modoOculos = ligado
        val janela = window
        if (ligado) {
            janela.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            janela.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        val atributos = janela.attributes
        atributos.screenBrightness = if (ligado) 1f
            else WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
        janela.attributes = atributos
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (modoOculos &&
            (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            canal?.invokeMethod("volume", null)
            return true // não muda o volume
        }
        return super.onKeyDown(keyCode, event)
    }
}
