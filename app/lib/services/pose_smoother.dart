import '../config/gesture_config.dart';
import '../models/hand_pose.dart';
import 'pose_classifier.dart';

/// Suaviza a pose frame a frame (docs/gestos.md):
///
/// - frames com confiança abaixo do limiar são **ignorados** (não contam
///   nem quebram a sequência);
/// - a pose só muda depois de aparecer em [framesParaEstabilizar] frames
///   seguidos, então um frame isolado de outra pose não muda nada;
/// - "sem mão" é tratado como uma pose a mais (`null`), com a mesma regra:
///   uma falha isolada do detector não derruba o gesto;
/// - apontar e pinça (o clique) valem com [framesParaEstabilizarClique] frames.
class PoseSmoother {
  PoseSmoother({
    this.limiar = GestureConfig.limiarConfianca,
    this.framesParaEstabilizar = GestureConfig.framesParaEstabilizar,
    this.framesParaEstabilizarClique =
        GestureConfig.framesParaEstabilizarClique,
  });

  final double limiar;
  final int framesParaEstabilizar;
  final int framesParaEstabilizarClique;

  HandPose? _estavel;
  HandPose? _candidata;
  int _contagem = 0;

  /// Pose estável atual; `null` = sem mão (ou ainda não estabilizou).
  HandPose? get estavel => _estavel;

  /// Recebe o resultado do classificador do frame (`null` se não há mão) e
  /// devolve a pose estável.
  HandPose? adicionar(ResultadoPose? resultado) {
    final HandPose? pose;
    if (resultado == null) {
      pose = null;
    } else if (resultado.confianca < limiar) {
      return _estavel; // frame incerto: ignorado
    } else {
      pose = resultado.pose;
    }

    if (pose == _candidata) {
      _contagem++;
    } else {
      _candidata = pose;
      _contagem = 1;
    }
    final precisa = pose == HandPose.apontar || pose == HandPose.pinca
        ? framesParaEstabilizarClique
        : framesParaEstabilizar;
    if (_contagem >= precisa) _estavel = pose;
    return _estavel;
  }

  void reiniciar() {
    _estavel = null;
    _candidata = null;
    _contagem = 0;
  }
}
