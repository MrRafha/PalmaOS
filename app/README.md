# App Flutter

Em construção. A arquitetura planejada (MVVM + Provider, serviços, viewmodels e telas) está em [`docs/arquitetura.md`](../docs/arquitetura.md).

Ordem de implementação:

1. Protótipo mínimo: câmera + pontos da mão desenhados na tela (escolha do pacote de landmarks).
2. `FeatureExtractor` + `PoseClassifier` + teste de consistência com `trained_model/test_vectors.json`.
3. Laboratório do modelo: classificar foto da câmera ou da galeria.
4. Modo de coleta (`features.csv`).
5. Shell: tela inicial, cursor, máquina de estados, apps Galeria e Câmera.
6. Modo óculos.
