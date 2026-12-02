import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/services/feature_extractor.dart';

/// Casos exportados pelo notebook (`MODO = "demo"`): pontos em pixels,
/// features esperadas e probabilidades do modelo.
List<Map<String, dynamic>> _carregarCasos() {
  final arquivo = File('test/fixtures/test_vectors.json');
  return (jsonDecode(arquivo.readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
}

List<Offset> _pontos(Map<String, dynamic> caso) => [
  for (final p in caso['pontos_px'] as List)
    Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
];

void main() {
  const extrator = FeatureExtractor();
  final casos = _carregarCasos();

  test('o fixture tem um caso por classe', () {
    expect(casos.map((c) => c['classe']), [
      'aberta',
      'punho',
      'apontar',
      'pinca',
      'outro',
    ]);
  });

  group('igual ao features_from_points do notebook', () {
    for (final caso in casos) {
      test('classe ${caso['classe']}', () {
        final obtido = extrator.extrair(_pontos(caso));
        final esperado = (caso['features'] as List)
            .map((v) => (v as num).toDouble())
            .toList();

        expect(obtido.length, FeatureExtractor.numFeatures);
        for (var i = 0; i < esperado.length; i++) {
          expect(
            obtido[i],
            closeTo(esperado[i], 1e-4),
            reason: 'feature $i (${i.isEven ? 'x' : 'y'}${i ~/ 2})',
          );
        }
      });
    }
  });

  group('invariância', () {
    final original = _pontos(casos.first);
    final base = extrator.extrair(original);

    void confere(List<Offset> transformados) {
      final obtido = extrator.extrair(transformados);
      for (var i = 0; i < base.length; i++) {
        expect(obtido[i], closeTo(base[i], 1e-4), reason: 'feature $i');
      }
    }

    test('translação', () {
      confere([for (final p in original) p + const Offset(137.5, -42.25)]);
    });

    test('escala', () {
      confere([for (final p in original) p * 2.7]);
    });

    test('rotação em torno do pulso', () {
      final pulso = original[0];
      const ang = 0.9; // ~52°
      final c = math.cos(ang), s = math.sin(ang);
      confere([
        for (final p in original)
          Offset(
            pulso.dx + c * (p.dx - pulso.dx) - s * (p.dy - pulso.dy),
            pulso.dy + s * (p.dx - pulso.dx) + c * (p.dy - pulso.dy),
          ),
      ]);
    });

    test('tudo junto', () {
      const ang = -2.3;
      final c = math.cos(ang), s = math.sin(ang);
      confere([
        for (final p in original)
          Offset(c * p.dx - s * p.dy, s * p.dx + c * p.dy) * 0.4 +
              const Offset(-300, 900),
      ]);
    });
  });

  test('pulso vira a origem e o ponto 9 fica em (0, -1)', () {
    final f = extrator.extrair(_pontos(casos[2]));
    expect(f[0], closeTo(0, 1e-6));
    expect(f[1], closeTo(0, 1e-6));
    expect(f[18], closeTo(0, 1e-4));
    expect(f[19], closeTo(-1, 1e-4));
  });

  test('rejeita quantidade errada de pontos', () {
    expect(
      () => extrator.extrair(List.filled(20, Offset.zero)),
      throwsArgumentError,
    );
  });
}
