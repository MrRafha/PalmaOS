import 'package:flutter/services.dart';

/// Liga o aparelho ao modo óculos: paisagem em tela cheia, tela sempre
/// ligada e brilho máximo, e avisa quando um botão de volume é apertado
/// (saída de emergência). A parte nativa está no `MainActivity.kt`.
class OculosService {
  OculosService({void Function()? aoApertarVolume}) {
    _canal.setMethodCallHandler((chamada) async {
      if (chamada.method == 'volume') aoApertarVolume?.call();
    });
  }

  static const _canal = MethodChannel('palmaos/oculos');

  /// Paisagem com o topo do celular para a esquerda, como no VR Box.
  static const orientacaoOculos = DeviceOrientation.landscapeLeft;

  Future<void> ativar(bool ligado) async {
    if (ligado) {
      await SystemChrome.setPreferredOrientations([orientacaoOculos]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    try {
      await _canal.invokeMethod<void>('ativar', ligado);
    } on MissingPluginException {
      // Fora do Android (testes): só a orientação muda.
    }
  }
}
