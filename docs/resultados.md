# Resultados

## Treino 4 — 11/12/2026 (pinça do clique)

No teste do Treino 3 o clique quase não saía. O rastro `[gesto]` mostrou a causa: a pinça feita **partindo do apontar** (outros dedos fechados) saía com 47–64% de confiança, abaixo do limiar de 0,7, ou como `outro` (75–89%). O dataset só tinha pinça com os outros dedos abertos ou meio abertos.

### Dataset

+118 amostras de pinça partindo do apontar (99% com o dedo médio dobrado) e +72 de apontar: **992 amostras** de `p01` (aberta 166, punho 170, apontar 238, pinça 289, outro 129).

### Modelo do app

- Acerta **983 de 992** no dataset (99,1%; treino + validação + teste juntos, ainda otimista com uma pessoa).
- Pinça do clique: **116 de 118** reconhecidas acima de 0,7.
- Erros restantes: apontar → aberta (4), e um caso isolado em cada outra classe. 9 amostras ficam abaixo de 0,7.

## Treino 3 — 11/12/2026 (dataset novo, uma pessoa)

### Dataset

Primeira geração do dataset começado do zero (PR #3), coletada com o app já em paisagem e só com a câmera traseira.

| Classe | Amostras |
|---|---|
| aberta | 166 |
| punho | 170 |
| apontar | 166 |
| pinça | 171 |
| outro | 129 |
| **Total** | **802** (`p01`, traseira) |

- Sem linhas quebradas, valores inválidos ou duplicatas; normalização conferida (pulso em 0, ponto 9 em (0, -1)).
- Pinça refeita: polegar encostado no indicador em todas as amostras (distância 0,05–0,12 nas features; no Treino 2 a média era 0,32).

### Modelo do app

- Treinado no Colab em modo `csv`. Com uma pessoa só, a divisão é aleatória e a validação cruzada por pessoa é pulada: a acurácia de teste é **otimista** (mesma mão no treino e no teste).
- No app (`pose_classifier_test`): acerta **797 de 802** amostras do dataset (99,4%, treino + validação + teste juntos) e bate com as probabilidades do Python (`model_vectors.json`).

### Próximos passos

- Coletar pelo menos mais 2 pessoas (mesma pinça, polegar encostado) para a validação cruzada por pessoa rodar pela primeira vez.

## Treino 2 — 02/12/2026 (duas pessoas, foco na câmera traseira)

### Dataset

Coleta nova com a **câmera traseira** (foco do modo óculos) e uma segunda pessoa (`p02`). Total de 2134 amostras.

| | aberta | punho | apontar | pinça | outro | total |
|---|---|---|---|---|---|---|
| eu — frontal | 132 | 111 | 75 | 107 | 41 | 466 |
| eu — traseira | 177 | 224 | 420 | 393 | 80 | 1294 |
| p02 — traseira | 65 | 76 | 78 | 116 | 39 | 374 |
| **total** | 374 | 411 | 573 | 616 | 160 | **2134** |

### Avaliação com pessoa nunca vista

Com duas pessoas, o notebook **treina com `eu` (treino 1408, validação 352) e testa com `p02` (374)**. É a primeira medida honesta: a mão do teste nunca foi vista no treino. Como a p02 só gravou na traseira, **o teste inteiro é da câmera traseira**.

| Modelo | Acurácia | F1 macro |
|---|---|---|
| Regressão Logística | 0,679 | 0,589 |
| Random Forest | 0,730 | 0,638 |
| **MLP** | **0,690** | — |

![Matriz de confusão do treino 2](img/treino2-matriz-confusao.png)

| real ↓ / previsto → | aberta | punho | apontar | pinça | outro |
|---|---|---|---|---|---|
| aberta | **0,75** | 0,25 | 0 | 0 | 0 |
| punho | 0 | **0,95** | 0 | 0,05 | 0 |
| apontar | 0 | 0 | **0,81** | 0,05 | 0,14 |
| pinça | 0,02 | 0,23 | 0,01 | **0,61** | 0,13 |
| outro | 0,59 | 0,33 | 0 | 0 | **0,08** |

**Leitura:**

- A queda de **0,942 (treino 1, mesma mão no teste) para 0,690 (mão nova)** mostra o quanto o treino 1 estava otimista: o modelo aprendeu a mão de uma pessoa.
- **Outro** quase nunca é acertado (8%): o "outro" da p02 foi lido como aberta (59%) ou punho (33%). É uma classe sem definição única: cada pessoa faz poses "aleatórias" diferentes, e muitas delas parecem mão aberta ou fechada.
- **Pinça → punho (23%)**: na mão da p02, vista pelas costas, a pinça se parece com a mão fechada.
- **Aberta → punho (25%)** e **apontar → outro (14%)** completam os erros. Punho é a classe mais estável (95%).

### Limiar de confiança

| Limiar | Cobertura | Acurácia nos aceitos |
|---|---|---|
| 0,0 | 100% | 0,690 |
| 0,5 | 98,1% | 0,695 |
| 0,6 | 96,0% | 0,705 |
| **0,7** | **90,4%** | **0,740** |
| 0,8 | 80,7% | 0,791 |
| 0,9 | 69,5% | 0,819 |

Mantido **0,7** por enquanto. Subir para 0,8 ganha 5 pontos de acurácia mas ignora 1 em cada 5 frames, o que deixaria os gestos lentos. Rever nos testes de uso.

### Modelo do app

Depois da avaliação, o notebook **retreina com as duas pessoas** (mesma arquitetura, número de épocas escolhido pelo early stopping) e é esse modelo que vai para o app. Ele já viu a mão da p02, então no uso real deve errar menos que 0,690 com ela, mas isso **não é uma medida de generalização**: só uma terceira pessoa mede isso.

### Próximos passos para o dataset

1. **Mais pessoas** (pelo menos 3–4): é o que mais pesa agora.
2. **Definir "outro" com um roteiro fixo** para todos gravarem igual (mão meio fechada, abrindo e fechando a pinça, dedos em posições intermediárias), evitando poses que são basicamente aberta ou punho.
3. **Pinça vista pelas costas** com a mão um pouco girada, para o polegar e o indicador aparecerem separados dos outros dedos.

---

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
