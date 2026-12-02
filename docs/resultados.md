# Resultados

## Treino 1 — 02/12/2026 (uma pessoa)

### Dataset

Coletado pelo modo de coleta do app (`dataset/features.csv`), no Galaxy M32, câmeras frontal e traseira.

| | aberta | punho | apontar | pinça | outro | total |
|---|---|---|---|---|---|---|
| frontal | 132 | 111 | 75 | 107 | 41 | 466 |
| traseira | 113 | 118 | 185 | 154 | 80 | 650 |
| **total** | 245 | 229 | 260 | 261 | 121 | **1116** |

- **Uma pessoa só.** Com menos de 3 pessoas o notebook usa divisão **aleatória estratificada** (treino 713, validação 179, teste 224), não divisão por pessoa. O teste tem amostras da mesma mão vista no treino, então **os números abaixo são otimistas**. O critério da etapa 4 (F1 macro ≥ 0,85 em pessoas nunca vistas) **ainda não pôde ser medido**.
- Augmentation: espelhamento (mão direita ↔ esquerda), treino passou de 713 para 2139 linhas.

### Comparação de modelos (conjunto de teste)

| Modelo | Acurácia | F1 macro |
|---|---|---|
| Regressão Logística | 0,830 | 0,822 |
| Random Forest | 0,929 | 0,929 |
| **MLP (escolhido)** | **0,942** | **0,938** |

MLP: normalização embutida → Dense 128 → Dropout → Dense 64 → Dropout → softmax 5. 14.170 parâmetros, 66 épocas (early stopping). `model.tflite` de 58 KB; concordância Keras × TFLite de 100% (diferença máxima de probabilidade 2,4·10⁻⁷).

### Por classe (MLP)

| Classe | Precisão | Recall | F1 | Amostras no teste |
|---|---|---|---|---|
| aberta | 0,907 | 1,000 | 0,951 | 49 |
| punho | 0,977 | 0,913 | 0,944 | 46 |
| apontar | 0,962 | 0,981 | 0,971 | 52 |
| pinça | 0,979 | 0,868 | 0,920 | 53 |
| outro | 0,852 | 0,958 | 0,902 | 24 |

### Matriz de confusão (normalizada por linha)

| real ↓ / previsto → | aberta | punho | apontar | pinça | outro |
|---|---|---|---|---|---|
| aberta | **1,00** | 0 | 0 | 0 | 0 |
| punho | 0,07 | **0,91** | 0 | 0 | 0,02 |
| apontar | 0 | 0 | **0,98** | 0 | 0,02 |
| pinça | 0,04 | 0,02 | 0,04 | **0,87** | 0,04 |
| outro | 0 | 0 | 0 | 0,04 | **0,96** |

- **Pinça** é a classe mais fraca (recall 0,87): escapa um pouco para todas as outras. Era esperado: é a pose mais sutil.
- **Punho → aberta (7%)** é estranho, porque são as poses mais diferentes. Pode ser amostra gravada no começo/fim do movimento. Vale checar com o app ao vivo (etapa 5).
- **Outro** tem só 24 amostras no teste (41 na frontal no dataset inteiro): o número é pouco confiável.

### Limiar de confiança

Abaixo do limiar o app ignora o frame (trata como "sem pose").

| Limiar | Cobertura | Acurácia nos aceitos |
|---|---|---|
| 0,0 | 100% | 0,942 |
| 0,5 | 98,2% | 0,950 |
| 0,6 | 96,9% | 0,959 |
| **0,7** | **95,1%** | **0,967** |
| 0,8 | 92,0% | 0,976 |
| 0,9 | 85,7% | 0,979 |

**Limiar escolhido: 0,7.** Descarta só ~5% dos frames e já tira boa parte dos erros. A partir de 0,8 o ganho de acurácia é pequeno e a cobertura cai rápido. Vai para `gesture_config.dart` na etapa 6; ajustar com os testes de uso (etapa 9).

### Próximos passos para o dataset

1. Coletar com **mais pessoas** (pelo menos 3) para medir de verdade em mãos nunca vistas.
2. Gravar mais **outro** e **apontar** na câmera frontal.
3. Gravar mais **pinça** quase fechada.
4. Comparar acurácia por câmera (frontal × traseira), um dos pontos do relatório.
