import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/models/hand_pose.dart';
import 'package:palmaos/services/dataset_recorder.dart';

Float32List _features(double v) => Float32List(42)..fillRange(0, 42, v);

void main() {
  late Directory dir;
  late File arquivo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('palmaos_coleta_');
    arquivo = File('${dir.path}/features.csv');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('cabeçalho no formato do notebook', () {
    final colunas = DatasetRecorder.cabecalho.split(',');
    expect(colunas.take(5), ['pessoa', 'classe', 'camera', 'x0', 'y0']);
    expect(colunas.last, 'y20');
    expect(colunas.length, 3 + 42);
  });

  test('cria o arquivo só com o cabeçalho', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();
    expect(await arquivo.readAsLines(), [DatasetRecorder.cabecalho]);
    expect(g.total, 0);
    expect(g.podeDesfazer, isFalse);
  });

  test('grava a sessão só ao encerrar e conta por classe e câmera', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();

    g.iniciarSessao();
    g.adicionar(
      pessoa: ' Ana Paula ',
      pose: HandPose.pinca,
      camera: CameraLado.frontal,
      features: _features(0.5),
    );
    g.adicionar(
      pessoa: 'Ana Paula',
      pose: HandPose.pinca,
      camera: CameraLado.frontal,
      features: _features(-0.25),
    );
    expect(g.contagem(HandPose.pinca, CameraLado.frontal), 2);
    expect((await arquivo.readAsLines()).length, 1, reason: 'ainda em memória');

    expect(await g.encerrarSessao(), 2);
    final linhas = await arquivo.readAsLines();
    expect(linhas.length, 3);
    final campos = linhas[1].split(',');
    expect(campos.take(4), ['ana-paula', 'pinca', 'frontal', '0.500000']);
    expect(campos.length, 45);
    expect(linhas[2].split(',')[3], '-0.250000');
  });

  test('recarregar conta o que já estava no arquivo', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();
    g.iniciarSessao();
    for (var i = 0; i < 3; i++) {
      g.adicionar(
        pessoa: 'p01',
        pose: HandPose.punho,
        camera: CameraLado.traseira,
        features: _features(i.toDouble()),
      );
    }
    await g.encerrarSessao();

    final outro = DatasetRecorder(arquivo);
    await outro.carregar();
    expect(outro.contagem(HandPose.punho, CameraLado.traseira), 3);
    expect(outro.contagem(HandPose.punho, CameraLado.frontal), 0);
    expect(outro.totalDaPose(HandPose.punho), 3);
    expect(outro.total, 3);
  });

  test('desfazer apaga só a última sessão', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();

    g.iniciarSessao();
    g.adicionar(
      pessoa: 'p01',
      pose: HandPose.aberta,
      camera: CameraLado.frontal,
      features: _features(1),
    );
    await g.encerrarSessao();
    final depoisDaPrimeira = await arquivo.readAsString();

    g.iniciarSessao();
    for (var i = 0; i < 4; i++) {
      g.adicionar(
        pessoa: 'p01',
        pose: HandPose.apontar,
        camera: CameraLado.frontal,
        features: _features(2),
      );
    }
    await g.encerrarSessao();
    expect(g.total, 5);

    expect(await g.desfazerUltimaSessao(), 4);
    expect(await arquivo.readAsString(), depoisDaPrimeira);
    expect(g.total, 1);
    expect(g.contagem(HandPose.apontar, CameraLado.frontal), 0);
    expect(g.podeDesfazer, isFalse, reason: 'só um nível de desfazer');
  });

  test('dataset novo guarda o antigo com a data e zera a contagem', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();
    g.iniciarSessao();
    g.adicionar(
      pessoa: 'p01',
      pose: HandPose.punho,
      camera: CameraLado.traseira,
      features: _features(3),
    );
    await g.encerrarSessao();
    final antigo = await arquivo.readAsString();

    final guardado = await g.arquivarERecomecar(
      DateTime(2026, 12, 10, 9, 5, 7),
    );
    expect(guardado!.path, endsWith('features-20261210-090507.csv'));
    expect(await guardado.readAsString(), antigo);
    expect(await arquivo.readAsLines(), [DatasetRecorder.cabecalho]);
    expect(g.total, 0);
    expect(g.podeDesfazer, isFalse);

    // Recarregar do disco confirma que o arquivo novo está vazio.
    final outro = DatasetRecorder(arquivo);
    await outro.carregar();
    expect(outro.total, 0);
  });

  test('dataset novo sem amostras não cria arquivo guardado', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();
    expect(await g.arquivarERecomecar(DateTime(2026)), isNull);
    expect(dir.listSync().length, 1);
  });

  test('descartar a sessão não grava nada', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();
    g.iniciarSessao();
    g.adicionar(
      pessoa: 'p01',
      pose: HandPose.outro,
      camera: CameraLado.frontal,
      features: _features(0),
    );
    g.descartarSessao();
    expect(g.total, 0);
    expect(await arquivo.readAsLines(), [DatasetRecorder.cabecalho]);
  });

  test('sessão vazia não vira "última sessão"', () async {
    final g = DatasetRecorder(arquivo);
    await g.carregar();
    g.iniciarSessao();
    expect(await g.encerrarSessao(), 0);
    expect(g.podeDesfazer, isFalse);
  });

  test('recusa arquivo com outro cabeçalho', () async {
    await arquivo.writeAsString('a,b,c\n1,2,3\n');
    await expectLater(
      DatasetRecorder(arquivo).carregar(),
      throwsFormatException,
    );
  });

  test('normaliza o nome da pessoa', () {
    expect(DatasetRecorder.normalizarPessoa('  João Silva '), 'joão-silva');
    expect(DatasetRecorder.normalizarPessoa('a,b;c"d'), 'a-b-c-d');
    expect(DatasetRecorder.normalizarPessoa('   '), '');
  });
}
