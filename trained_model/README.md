# Modelo treinado

Coloque aqui os arquivos gerados pelo notebook (`trained_model.zip`):

| Arquivo | Conteúdo |
|---|---|
| `model.tflite` | MLP com a normalização estatística embutida. Entrada `float32 [1, 42]`, saída `float32 [1, 5]` |
| `labels.txt` | Ordem das classes: `aberta, punho, apontar, pinca, outro` |
| `feature_spec.json` | Passos da normalização geométrica e ordem das features |
| `test_vectors.json` | Pontos brutos, features e probabilidades esperadas, para o teste de consistência no app |

> Não versione um modelo treinado em modo `demo`: ele aprendeu mãos sintéticas.
