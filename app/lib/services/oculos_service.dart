import 'package:flutter/services.dart';

/// Liga o aparelho ao modo óculos: tela cheia, tela sempre ligada e
/// brilho máximo, e avisa quando um botão de volume é apertado
/// (saída de emergência). A parte nativa está no `MainActivity.kt`.
class OculosService {
  OculosService({void Function()? aoApertarVolume}) {
    _canal.setMethodCallHandler((chamada) async {
      if (chamada.method == 'volume') aoApertarVolume?.call();
    });
  }

  static const _canal = MethodChannel('palmaos/oculos');

  Future<void> ativar(bool ligado) async {
    await SystemChrome.setEnabledSystemUIMode(
      ligado ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    try {
      await _canal.invokeMethod<void>('ativar', ligado);
    } on MissingPluginException {
      // Fora do Android (testes): só o modo da tela muda.
    }
  }
}
