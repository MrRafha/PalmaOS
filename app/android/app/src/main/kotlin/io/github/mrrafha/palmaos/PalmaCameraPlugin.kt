package io.github.mrrafha.palmaos

import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CaptureRequest
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Range
import android.util.Size
import android.view.Surface
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.Camera2Interop
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceRequest
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Câmera do app com CameraX (Etapa 8b).
 *
 * - `Preview` em alta resolução direto numa textura do Flutter: a imagem não
 *   passa pelo Dart e fica a 30 fps mesmo com a detecção mais lenta.
 * - `ImageAnalysis` em baixa resolução (YUV) para a detecção da mão. Modelo
 *   "puxar": o Kotlin guarda só o frame mais recente e o Dart pede o próximo
 *   (`proximo`) quando termina o anterior. Nada se acumula.
 * - Preview e análise em 4:3, que é a proporção do sensor: as duas imagens
 *   têm o mesmo campo de visão, então os pontos ficam alinhados com o preview.
 * - Exposição automática presa em 30 fps (`[30, 30]`) quando o aparelho
 *   aceita; senão a faixa mais próxima que chega a 30.
 *
 * - `ImageCapture` para as fotos do app Câmera, em resolução alta. Se o
 *   aparelho não aceitar os três usos juntos, abre sem ele (sem foto).
 *
 * Canal "palmaos/camera_nativa":
 * - `abrir` (frontal, rotacaoTela) → mapa com `textureId`, tamanhos,
 *   rotação do preview, faixa de fps, câmeras disponíveis;
 * - `orientar` (rotacaoTela) → nova rotação do preview;
 * - `proximo` → próximo frame da análise (mapa com planos YUV);
 * - `tirarFoto` → caminho do JPEG;
 * - `estatisticas` → fps da análise medido no Kotlin;
 * - `fechar`.
 *
 * `rotacaoTela` é a rotação da interface (`Surface.ROTATION_*`): 0 em
 * retrato, 1 no modo óculos (paisagem).
 */
@ExperimentalCamera2Interop
class PalmaCameraPlugin(
    private val contexto: Context,
    private val dono: LifecycleOwner,
    mensageiro: BinaryMessenger,
    private val texturas: TextureRegistry,
) : MethodChannel.MethodCallHandler {

    private val canal = MethodChannel(mensageiro, "palmaos/camera_nativa")
    private val principal = Handler(Looper.getMainLooper())
    private val executorAnalise: ExecutorService = Executors.newSingleThreadExecutor()

    private var provedor: ProcessCameraProvider? = null
    private var produtor: TextureRegistry.SurfaceProducer? = null
    private var preview: Preview? = null
    private var analise: ImageAnalysis? = null
    private var captura: ImageCapture? = null
    private var infoCamera: androidx.camera.core.CameraInfo? = null
    private var texturaGira = false

    // Acesso só na thread principal.
    private var ultimoQuadro: Map<String, Any>? = null
    private var pedidoPendente: MethodChannel.Result? = null

    // fps da análise (frames entregues pela câmera), medido no Kotlin.
    private var contagemFrames = 0
    private var inicioContagem = 0L
    private var fpsAnalise = 0.0

    init {
        canal.setMethodCallHandler(this)
    }

    override fun onMethodCall(chamada: MethodCall, resultado: MethodChannel.Result) {
        when (chamada.method) {
            "abrir" -> abrir(
                larguraPreview = chamada.argument<Int>("larguraPreview") ?: 1280,
                larguraAnalise = chamada.argument<Int>("larguraAnalise") ?: 320,
                frontal = chamada.argument<Boolean>("frontal") ?: false,
                rotacaoTela = chamada.argument<Int>("rotacaoTela") ?: Surface.ROTATION_0,
                resultado = resultado,
            )
            "orientar" -> {
                val rotacaoTela = chamada.argument<Int>("rotacaoTela") ?: Surface.ROTATION_0
                preview?.targetRotation = rotacaoTela
                analise?.targetRotation = rotacaoTela
                captura?.targetRotation = rotacaoTela
                resultado.success(rotacaoPreview(rotacaoTela))
            }
            "proximo" -> proximo(resultado)
            "tirarFoto" -> tirarFoto(resultado)
            "estatisticas" -> resultado.success(mapOf("fpsAnalise" to fpsAnalise))
            "fechar" -> {
                fechar()
                resultado.success(null)
            }
            else -> resultado.notImplemented()
        }
    }

    private fun abrir(
        larguraPreview: Int,
        larguraAnalise: Int,
        frontal: Boolean,
        rotacaoTela: Int,
        resultado: MethodChannel.Result,
    ) {
        fechar()
        val futuro = ProcessCameraProvider.getInstance(contexto)
        futuro.addListener({
            try {
                val p = futuro.get()
                provedor = p
                resultado.success(ligar(p, larguraPreview, larguraAnalise, frontal, rotacaoTela))
            } catch (e: Exception) {
                Log.e(TAG, "Falha ao abrir a câmera", e)
                fechar()
                resultado.error("erro_camera", e.message ?: e.toString(), null)
            }
        }, ContextCompat.getMainExecutor(contexto))
    }

    private fun ligar(
        p: ProcessCameraProvider,
        larguraPreview: Int,
        larguraAnalise: Int,
        frontal: Boolean,
        rotacaoTela: Int,
    ): Map<String, Any> {
        val temFrontal = p.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)
        val temTraseira = p.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)
        val usarFrontal = if (frontal) temFrontal else !temTraseira
        val seletor = if (usarFrontal) CameraSelector.DEFAULT_FRONT_CAMERA
            else CameraSelector.DEFAULT_BACK_CAMERA
        val info = p.availableCameraInfos.firstOrNull { seletor.filter(listOf(it)).isNotEmpty() }
            ?: throw IllegalStateException("Nenhuma câmera encontrada")
        val faixa = escolherFaixaFps(info)

        val novoPreview = Preview.Builder()
            .setResolutionSelector(seletor43(larguraPreview))
            .setTargetRotation(rotacaoTela)
            .also { Camera2Interop.Extender(it).setCaptureRequestOption(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, faixa) }
            .build()

        val novaAnalise = ImageAnalysis.Builder()
            .setResolutionSelector(seletor43(larguraAnalise))
            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
            .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
            .setTargetRotation(rotacaoTela)
            .also { Camera2Interop.Extender(it).setCaptureRequestOption(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, faixa) }
            .build()

        val novoProdutor = texturas.createSurfaceProducer()
        produtor = novoProdutor
        novoPreview.setSurfaceProvider { pedido -> fornecerSuperficie(novoProdutor, pedido) }
        novaAnalise.setAnalyzer(executorAnalise) { imagem -> aoAnalisar(imagem) }

        val novaCaptura = ImageCapture.Builder()
            .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
            .setResolutionSelector(seletor43(1920))
            .setTargetRotation(rotacaoTela)
            .build()

        p.unbindAll()
        captura = try {
            p.bindToLifecycle(dono, seletor, novoPreview, novaAnalise, novaCaptura)
            novaCaptura
        } catch (e: IllegalArgumentException) {
            // Combinação não suportada: fica sem foto, mas com imagem e detecção.
            Log.w(TAG, "Sem ImageCapture neste aparelho", e)
            p.unbindAll()
            p.bindToLifecycle(dono, seletor, novoPreview, novaAnalise)
            null
        }
        preview = novoPreview
        analise = novaAnalise
        infoCamera = info
        texturaGira = novoProdutor.handlesCropAndRotation()
        inicioContagem = SystemClock.elapsedRealtime()
        contagemFrames = 0

        val tamPreview = novoPreview.resolutionInfo?.resolution ?: Size(0, 0)
        val tamAnalise = novaAnalise.resolutionInfo?.resolution ?: Size(0, 0)
        Log.i(TAG, "aberta: frontal=$usarFrontal preview=${tamPreview} analise=${tamAnalise} " +
            "fps=$faixa gira=$texturaGira foto=${captura != null}")
        return mapOf(
            "textureId" to novoProdutor.id(),
            "larguraPreview" to tamPreview.width,
            "alturaPreview" to tamPreview.height,
            "larguraAnalise" to tamAnalise.width,
            "alturaAnalise" to tamAnalise.height,
            "rotacaoSensor" to info.sensorRotationDegrees,
            "texturaGira" to texturaGira,
            "rotacaoPreview" to rotacaoPreview(rotacaoTela),
            "frontal" to usarFrontal,
            "temFrontal" to temFrontal,
            "temTraseira" to temTraseira,
            "fotoDisponivel" to (captura != null),
            "fpsMin" to faixa.lower,
            "fpsMax" to faixa.upper,
        )
    }

    /**
     * Graus (horário) que o Dart gira a textura para ela ficar de pé com a
     * interface em [rotacaoTela]. Mesma conta do `rotationDegrees` da
     * análise, então preview e pontos giram igual. Quando a textura já
     * aplica a rotação do sensor (`texturaGira`), falta só a da interface.
     */
    private fun rotacaoPreview(rotacaoTela: Int): Int {
        val info = infoCamera ?: return 0
        val total = info.getSensorRotationDegrees(rotacaoTela)
        return if (texturaGira) {
            (total - info.getSensorRotationDegrees(Surface.ROTATION_0) + 360) % 360
        } else {
            total
        }
    }

    private fun tirarFoto(resultado: MethodChannel.Result) {
        val c = captura
        if (c == null) {
            resultado.error("sem_foto", "Este aparelho não tira foto junto com a análise.", null)
            return
        }
        val arquivo = File(contexto.cacheDir, "palmaos_${System.currentTimeMillis()}.jpg")
        c.takePicture(
            ImageCapture.OutputFileOptions.Builder(arquivo).build(),
            ContextCompat.getMainExecutor(contexto),
            object : ImageCapture.OnImageSavedCallback {
                override fun onImageSaved(saida: ImageCapture.OutputFileResults) {
                    resultado.success(arquivo.absolutePath)
                }

                override fun onError(e: ImageCaptureException) {
                    Log.e(TAG, "Falha ao tirar foto", e)
                    resultado.error("erro_foto", e.message ?: e.toString(), null)
                }
            },
        )
    }

    /** 4:3 com o lado maior perto de [largura]. */
    private fun seletor43(largura: Int): ResolutionSelector = ResolutionSelector.Builder()
        .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
        .setResolutionStrategy(
            ResolutionStrategy(
                Size(largura, largura * 3 / 4),
                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
            )
        )
        .build()

    /** `[30, 30]` se existir; senão a faixa com máximo 30 e o maior mínimo. */
    private fun escolherFaixaFps(info: androidx.camera.core.CameraInfo): Range<Int> {
        val faixas = Camera2CameraInfo.from(info)
            .getCameraCharacteristic(CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES)
            ?.toList().orEmpty()
        Log.i(TAG, "faixas de fps disponíveis: $faixas")
        return faixas.firstOrNull { it.lower == 30 && it.upper == 30 }
            ?: faixas.filter { it.upper == 30 }.maxByOrNull { it.lower }
            ?: Range(15, 30)
    }

    private fun fornecerSuperficie(
        p: TextureRegistry.SurfaceProducer,
        pedido: SurfaceRequest,
    ) {
        p.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
            override fun onSurfaceAvailable() {}
            override fun onSurfaceCleanup() {
                pedido.invalidate()
            }
        })
        p.setSize(pedido.resolution.width, pedido.resolution.height)
        val superficie = p.forcedNewSurface
        pedido.provideSurface(superficie, executorAnalise) { superficie.release() }
    }

    /** Thread da análise: copia os planos e solta a imagem logo. */
    private fun aoAnalisar(imagem: ImageProxy) {
        val quadro: Map<String, Any>
        try {
            quadro = mapOf(
                "largura" to imagem.width,
                "altura" to imagem.height,
                "rotacao" to imagem.imageInfo.rotationDegrees,
                "tempoNs" to imagem.imageInfo.timestamp,
                "planos" to imagem.planes.map { plano ->
                    val buf = plano.buffer
                    val bytes = ByteArray(buf.remaining())
                    buf.get(bytes)
                    mapOf(
                        "bytes" to bytes,
                        "bytesPorLinha" to plano.rowStride,
                        "bytesPorPixel" to plano.pixelStride,
                    )
                },
            )
        } finally {
            imagem.close()
        }
        principal.post { entregar(quadro) }
    }

    /** Thread principal. */
    private fun entregar(quadro: Map<String, Any>) {
        if (analise == null) return // chegou depois de fechar
        contarFrame()
        val pedido = pedidoPendente
        if (pedido != null) {
            pedidoPendente = null
            pedido.success(quadro)
        } else {
            ultimoQuadro = quadro // substitui o anterior, que ninguém pediu
        }
    }

    private fun proximo(resultado: MethodChannel.Result) {
        val quadro = ultimoQuadro
        if (quadro != null) {
            ultimoQuadro = null
            resultado.success(quadro)
            return
        }
        if (analise == null) {
            resultado.success(null) // câmera fechada
            return
        }
        pedidoPendente?.success(null) // só um pedido por vez
        pedidoPendente = resultado
    }

    private fun contarFrame() {
        contagemFrames++
        val agora = SystemClock.elapsedRealtime()
        val passou = agora - inicioContagem
        if (passou >= 1000) {
            fpsAnalise = contagemFrames * 1000.0 / passou
            contagemFrames = 0
            inicioContagem = agora
        }
    }

    fun fechar() {
        analise?.clearAnalyzer()
        provedor?.unbindAll()
        preview = null
        analise = null
        captura = null
        infoCamera = null
        produtor?.release()
        produtor = null
        ultimoQuadro = null
        pedidoPendente?.success(null)
        pedidoPendente = null
        fpsAnalise = 0.0
    }

    fun liberar() {
        fechar()
        canal.setMethodCallHandler(null)
        executorAnalise.shutdown()
    }

    companion object {
        private const val TAG = "PalmaCamera"
    }
}
