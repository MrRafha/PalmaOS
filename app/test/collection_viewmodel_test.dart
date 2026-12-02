import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/config/coleta_config.dart';
import 'package:palmaos/models/hand_frame.dart';
import 'package:palmaos/models/hand_pose.dart';
import 'package:palmaos/services/dataset_recorder.dart';
import 'package:palmaos/viewmodels/collection_viewmodel.dart';
import 'package:palmaos/viewmodels/hand_tracking_viewmodel.dart';

HandFrame _comMao() => HandFrame(
  pontos: List.generate(21, (i) => Offset(100 + i * 3.0, 300 - i * 7.0)),
  tamanhoImagem: const Size(240, 320),
  score: 1,
);

HandFrame _semMao() =>
    const HandFrame(pontos: null, tamanhoImagem: Size(240, 320));

void main() {
  late Directory dir;
  late DateTime relogio;
  late HandTrackingViewModel rastreamento;
  late CollectionViewModel coleta;
  late DatasetRecorder gravador;

  void avancar(Duration d) {
    relogio = relogio.add(d);
    coleta.verificarTempo();
  }

  /// Espera a gravação no arquivo terminar (até 10 s: no Windows a primeira
  /// escrita pode demorar enquanto os testes ainda estão carregando).
  Future<void> esperarSalvar() async {
    for (var i = 0; i < 1000 && coleta.fase != FaseColeta.parado; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(coleta.fase, FaseColeta.parado, reason: 'gravação não terminou');
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('palmaos_vm_');
    relogio = DateTime(2026, 12, 2, 10);
    rastreamento = HandTrackingViewModel();
    gravador = DatasetRecorder(File('${dir.path}/features.csv'));
    coleta = CollectionViewModel(
      rastreamento,
      abrirGravador: () async => gravador,
      agora: () => relogio,
      compartilhar: (_) async {},
    );
    await coleta.carregar();
    rastreamento.simularFrame(_semMao()); // câmera "rodando"
  });

  tearDown(() async {
    coleta.dispose();
    await dir.delete(recursive: true);
  });

  test('não grava sem o nome da pessoa', () {
    expect(coleta.podeGravar, isFalse);
    coleta.definirPessoa('   ');
    expect(coleta.podeGravar, isFalse);
    coleta.definirPessoa('p01');
    expect(coleta.podeGravar, isTrue);
  });

  test('contagem de 3 s, grava 10 s e para sozinho', () async {
    coleta.definirPessoa('p01');
    coleta.definirPose(HandPose.pinca);
    coleta.gravar();
    expect(coleta.fase, FaseColeta.contagem);
    expect(coleta.segundosRestantes, 3);

    // Durante a contagem nada é gravado.
    rastreamento.simularFrame(_comMao());
    avancar(const Duration(seconds: 2));
    expect(coleta.fase, FaseColeta.contagem);
    expect(coleta.amostrasNaSessao, 0);

    avancar(const Duration(seconds: 1));
    expect(coleta.fase, FaseColeta.gravando);
    expect(coleta.segundosRestantes, 10);

    avancar(const Duration(milliseconds: 9999));
    expect(coleta.fase, FaseColeta.gravando);
    avancar(const Duration(milliseconds: 1));
    await esperarSalvar();
    expect(coleta.fase, FaseColeta.parado);
  });

  test('no máximo 5 amostras por segundo', () async {
    coleta.definirPessoa('p01');
    coleta.definirPose(HandPose.apontar);
    coleta.gravar();
    avancar(ColetaConfig.contagemRegressiva);
    expect(coleta.fase, FaseColeta.gravando);

    // 25 frames por segundo (um a cada 40 ms) durante 2 s, todos com mão:
    // só os de 0, 200, 400... 1800 ms viram amostra.
    for (var i = 0; i < 50; i++) {
      rastreamento.simularFrame(_comMao());
      avancar(const Duration(milliseconds: 40));
    }
    expect(coleta.amostrasNaSessao, 10);

    avancar(ColetaConfig.duracaoGravacao);
    await esperarSalvar();
    // Sem câmera aberta no teste, a câmera atual conta como traseira.
    expect(coleta.contagem(HandPose.apontar, coleta.cameraAtual), 10);
    expect(coleta.totalDaPose(HandPose.apontar), 10);
    expect(coleta.podeDesfazer, isTrue);
  });

  test('frames sem mão são ignorados', () async {
    coleta.definirPessoa('p01');
    coleta.gravar();
    avancar(ColetaConfig.contagemRegressiva);

    // Alterna sem mão / com mão a cada 300 ms: só os com mão contam.
    for (var i = 0; i < 6; i++) {
      rastreamento.simularFrame(i.isEven ? _semMao() : _comMao());
      avancar(const Duration(milliseconds: 300));
    }
    expect(coleta.amostrasNaSessao, 3);
  });

  test('sem mão nenhuma, não grava nada', () async {
    coleta.definirPessoa('p01');
    coleta.gravar();
    avancar(ColetaConfig.contagemRegressiva);
    for (var i = 0; i < 20; i++) {
      rastreamento.simularFrame(_semMao());
      avancar(const Duration(milliseconds: 250));
    }
    avancar(ColetaConfig.duracaoGravacao);
    await esperarSalvar();
    expect(coleta.total, 0);
    expect(coleta.podeDesfazer, isFalse);
  });

  test('cancelar descarta a sessão', () async {
    coleta.definirPessoa('p01');
    coleta.gravar();
    avancar(ColetaConfig.contagemRegressiva);
    rastreamento.simularFrame(_comMao());
    expect(coleta.amostrasNaSessao, 1);
    coleta.cancelar();
    expect(coleta.fase, FaseColeta.parado);
    expect(coleta.total, 0);
  });

  test('desfazer remove a última gravação', () async {
    coleta.definirPessoa('p01');
    coleta.gravar();
    avancar(ColetaConfig.contagemRegressiva);
    for (var i = 0; i < 5; i++) {
      rastreamento.simularFrame(_comMao());
      avancar(const Duration(milliseconds: 250));
    }
    avancar(ColetaConfig.duracaoGravacao);
    await esperarSalvar();
    expect(coleta.total, 5);

    await coleta.desfazerUltima();
    expect(coleta.total, 0);
    expect(coleta.podeDesfazer, isFalse);
  });

  test('não troca de classe durante a gravação', () {
    coleta.definirPessoa('p01');
    coleta.definirPose(HandPose.punho);
    coleta.gravar();
    coleta.definirPose(HandPose.aberta);
    expect(coleta.pose, HandPose.punho);
  });
}
