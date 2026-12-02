/// Poses que o classificador reconhece. A ordem é a do `labels.txt`.
enum HandPose {
  aberta('Aberta'),
  punho('Punho'),
  apontar('Apontar'),
  pinca('Pinça'),
  outro('Outro');

  const HandPose(this.rotulo);

  /// Nome para mostrar na interface.
  final String rotulo;

  /// Nome usado no CSV e no `labels.txt`.
  String get id => name;

  static HandPose? porId(String id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// Câmera de onde veio a amostra (coluna `camera` do CSV).
enum CameraLado {
  frontal,
  traseira;

  static CameraLado? porId(String id) {
    for (final c in values) {
      if (c.name == id) return c;
    }
    return null;
  }
}
