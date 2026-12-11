import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import 'galeria_viewmodel.dart';
import 'hand_tracking_viewmodel.dart';

/// App Câmera: tira foto em resolução alta com a mesma câmera do
/// rastreamento (sem parar a detecção) e salva na galeria.
class CameraAppViewModel extends ChangeNotifier {
  CameraAppViewModel(this._rastreamento);

  final HandTrackingViewModel _rastreamento;

  bool _salvando = false;
  String? _mensagem;
  Uint8List? _ultimaFoto;
  int _fotosTiradas = 0;
  bool _liberado = false;

  bool get salvando => _salvando;
  String? get mensagem => _mensagem;
  Uint8List? get ultimaFoto => _ultimaFoto;

  /// Muda a cada foto (para o flash na tela).
  int get fotosTiradas => _fotosTiradas;

  Future<void> tirarFoto() async {
    if (_salvando) return;
    _salvando = true;
    _mensagem = null;
    _notificar();
    try {
      final arquivo = File(await _rastreamento.tirarFoto());
      _fotosTiradas++;
      _ultimaFoto = await arquivo.readAsBytes();
      _notificar();
      await PhotoManager.requestPermissionExtend(
        requestOption: GaleriaViewModel.permissaoFotos,
      );
      final agora = DateTime.now();
      await PhotoManager.editor.saveImageWithPath(
        arquivo.path,
        title: 'PalmaOS_${agora.millisecondsSinceEpoch}.jpg',
      );
      _mensagem = 'Foto salva na galeria';
    } catch (e) {
      _mensagem = 'Não foi possível tirar a foto: $e';
    } finally {
      _salvando = false;
      _notificar();
    }
  }

  void _notificar() {
    if (!_liberado) notifyListeners();
  }

  @override
  void dispose() {
    _liberado = true;
    super.dispose();
  }
}
