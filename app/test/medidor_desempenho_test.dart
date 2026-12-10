import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/services/medidor_desempenho.dart';

void main() {
  test('resume fps da câmera, da detecção, tempos e quadros lentos', () {
    var agora = Duration.zero;
    final linhas = <String>[];
    final m = MedidorDesempenho(
      janela: const Duration(seconds: 1),
      relogio: () => agora,
      escrever: linhas.add,
    );

    // 1 s de câmera a 30 fps; a detecção termina 1 frame a cada 2.
    for (var i = 0; i <= 30; i++) {
      agora = Duration(microseconds: (i * 1e6 / 30).round());
      if (i < 30) {
        m.quadroInterface(Duration(milliseconds: i % 10 == 0 ? 20 : 8));
        if (i.isEven) {
          m
            ..tempo(EtapaPipeline.detectar, const Duration(milliseconds: 40))
            ..frameDetectado();
        }
      }
      m.frameDaCamera();
    }

    expect(linhas, hasLength(1));
    final l = linhas.single;
    expect(l, startsWith('[medir] '));
    expect(l, contains('camera=30.0fps'));
    expect(l, contains('intervalo 33.3ms'));
    expect(l, contains('deteccao=15.0fps'));
    expect(l, contains('detectar=40.0ms'));
    expect(l, contains('lentos=10%'));
    expect(m.ultimoResumo, l);
  });

  test('desligado não mede nada', () {
    var agora = Duration.zero;
    final linhas = <String>[];
    final m = MedidorDesempenho(
      janela: const Duration(milliseconds: 10),
      relogio: () => agora,
      escrever: linhas.add,
    )..ligado = false;
    for (var i = 0; i < 5; i++) {
      agora += const Duration(milliseconds: 20);
      m.frameDaCamera();
    }
    expect(linhas, isEmpty);
  });
}
