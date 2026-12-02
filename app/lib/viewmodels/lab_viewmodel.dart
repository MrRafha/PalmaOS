import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/hand_frame.dart';
import '../services/feature_extractor.dart';
import '../services/hand_landmark_service.dart';
import '../services/pose_classifier.dart';

enum OrigemFoto { camera, galeria }

/// Laboratório: classifica a pose da mão numa foto da câmera ou da galeria,
/// com o mesmo detector, extrator e modelo do uso ao vivo.
class LabViewModel extends ChangeNotifier {
  LabViewModel({
    HandLandmarkService? detector,
    Future<PoseClassifier> Function()? carregarClassificador,
    Future<Uint8List?> Function(OrigemFoto origem)? escolherFoto,
  }) : _detector = detector ?? HandLandmarkService(rastrear: false),
       _carregarClassificador = carregarClassificador ?? PoseClassifier.carregar,
       _escolherFoto = escolherFoto ?? _escolherFotoPadrao;

  final HandLandmarkService _detector;
  final Future<PoseClassifier> Function() _carregarClassificador;
  final Future<Uint8List?> Function(OrigemFoto) _escolherFoto;
  final FeatureExtractor _extrator = const FeatureExtractor();

  PoseClassifier? _classificador;
  Uint8List? _foto;
  HandFrame? _resultado;
  bool _processando = false;
  String? _erro;
  bool _liberado = false;

  Uint8List? get foto => _foto;
  HandFrame? get resultado => _resultado;
  bool get processando => _processando;
  String? get erro => _erro;

  Future<void> abrirFoto(OrigemFoto origem) async {
    if (_processando) return;
    _erro = null;
    final Uint8List? bytes;
    try {
      bytes = await _escolherFoto(origem);
    } catch (e) {
      _erro = origem == OrigemFoto.camera
          ? 'Não foi possível abrir a câmera: $e'
          : 'Não foi possível abrir a galeria: $e';
      _notificar();
      return;
    }
    if (bytes == null) return; // usuário cancelou
    await classificarFoto(bytes);
  }

  /// Detecta a mão e classifica a pose de uma foto já carregada.
  Future<void> classificarFoto(Uint8List bytes) async {
    _foto = bytes;
    _resultado = null;
    _processando = true;
    _notificar();
    try {
      _classificador ??= await _carregarClassificador();
      final frame = await _detector.detectarFoto(bytes);
      final pontos = frame.pontos;
      _resultado = pontos == null
          ? frame
          : frame.comPose(_classificador!.classificar(_extrator.extrair(pontos)));
    } catch (e) {
      _erro = 'Erro ao processar a foto: $e';
    } finally {
      _processando = false;
      _notificar();
    }
  }

  void _notificar() {
    if (!_liberado) notifyListeners();
  }

  @override
  void dispose() {
    _liberado = true;
    _detector.liberar();
    _classificador?.fechar();
    super.dispose();
  }

  static Future<Uint8List?> _escolherFotoPadrao(OrigemFoto origem) async {
    final arquivo = await ImagePicker().pickImage(
      source: origem == OrigemFoto.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      // Foto menor = detecção mais rápida; a mão continua bem visível.
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 90,
    );
    return arquivo?.readAsBytes();
  }
}
