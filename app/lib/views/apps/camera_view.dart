import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/camera_app_viewmodel.dart';
import '../../viewmodels/hand_tracking_viewmodel.dart';
import '../widgets/hand_preview.dart';
import '../widgets/hover_target.dart';

/// App Câmera: preview com os pontos da mão e botões grandes para tirar
/// foto (clique por gesto ou toque) e trocar de câmera.
class CameraView extends StatelessWidget {
  const CameraView({super.key});

  @override
  Widget build(BuildContext context) {
    final rastreamento = context.watch<HandTrackingViewModel>();
    final camera = context.watch<CameraAppViewModel>();
    final controller = rastreamento.cameraController;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (controller != null && controller.value.isInitialized)
            CameraFundo(
              controller: controller,
              frame: rastreamento.frame,
              espelhar: rastreamento.isFrontal,
            )
          else
            const Center(child: CircularProgressIndicator()),
          // Flash branco a cada foto.
          IgnorePointer(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(camera.fotosTiradas),
              tween: Tween(begin: camera.fotosTiradas == 0 ? 0 : 0.8, end: 0),
              duration: const Duration(milliseconds: 350),
              builder: (context, o, _) =>
                  ColoredBox(color: Colors.white.withValues(alpha: o)),
            ),
          ),
          if (camera.mensagem case final msg?)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 64,
              left: 24,
              right: 24,
              child: Text(
                msg,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, color: Colors.white),
              ),
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 32,
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Miniatura(camera: camera),
                  HoverTarget(
                    raio: 48,
                    aoAcionar: camera.salvando ? null : camera.tirarFoto,
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: Colors.white54, width: 6),
                      ),
                      child: camera.salvando
                          ? const Padding(
                              padding: EdgeInsets.all(28),
                              child: CircularProgressIndicator(
                                color: Colors.black,
                              ),
                            )
                          : const Icon(
                              Icons.photo_camera,
                              size: 44,
                              color: Colors.black,
                            ),
                    ),
                  ),
                  HoverTarget(
                    raio: 36,
                    aoAcionar: rastreamento.podeTrocarCamera
                        ? rastreamento.trocarCamera
                        : null,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white24,
                      ),
                      child: const Icon(Icons.cameraswitch, size: 36),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.camera});

  final CameraAppViewModel camera;

  @override
  Widget build(BuildContext context) {
    final foto = camera.ultimaFoto;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        height: 72,
        child: foto == null
            ? const ColoredBox(color: Colors.white10)
            : Image.memory(foto, fit: BoxFit.cover, cacheWidth: 200),
      ),
    );
  }
}
