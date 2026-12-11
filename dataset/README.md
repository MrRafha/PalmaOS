# Dataset

## Classes

| Classe | Pose |
|---|---|
| `aberta` | Mão espalmada, dedos estendidos |
| `punho` | Mão fechada |
| `apontar` | Só o indicador estendido |
| `pinca` | Ponta do polegar encostada na ponta do indicador |
| `outro` | Qualquer outra pose: transições, dedos meio dobrados, "joinha", "paz e amor"... |

## Como coletar

- **Duas perspectivas:**
  - *modo suporte:* celular a 30–50 cm, câmera frontal, palma da mão voltada para a câmera;
  - *modo óculos:* celular dentro do óculos (ou na altura dos olhos), câmera traseira, mão vista pelas costas.
- Use as **duas mãos**, varie a distância, a inclinação da mão, o fundo e a iluminação.
- Meta: **pelo menos 3 pessoas** e **150+ amostras por classe** no total. Mais pessoas importam mais do que mais fotos da mesma pessoa.
- Capture bastante `pinca` quase fechada e `apontar` com o polegar solto: são as classes mais parecidas.
- Capture `outro` de verdade: os momentos **entre** um gesto e outro.

O jeito mais rápido é o **modo de coleta do app**: escolhe a classe, segura o gesto e o app grava as features de vários frames por segundo direto no `features.csv`.

## Organização (modo `imagens`)

O nome da pessoa vem **antes do `_`** no nome do arquivo. O notebook usa isso para separar treino e teste por pessoa. Um sufixo indicando a câmera ajuda na análise por perspectiva:

```text
dataset/
├── aberta/    rafael_frontal_001.jpg, rafael_traseira_001.jpg, ana_frontal_001.jpg ...
├── punho/
├── apontar/
├── pinca/
└── outro/
```

Compacte como `dataset.zip`, **mantendo a pasta `dataset/` na raiz do ZIP**.

## Organização (modo `csv`)

```text
pessoa,classe,x0,y0,x1,y1,...,x20,y20
```

As features já normalizadas, na ordem de `feature_names` em `trained_model/feature_spec.json`. Uma coluna extra `camera` (`frontal`/`traseira`) é opcional e é ignorada no treino.

## Gerações do dataset

- `features.csv`: a geração atual, começada do zero em 10/12/2026. Em 11/12/2026: 802 amostras de `p01`, câmera traseira (aberta 166, punho 170, apontar 166, pinça 171, outro 129). Pinça com o polegar encostado no indicador (distância 0,05–0,12 nas features). Depois, +72 de apontar e +118 de pinça partindo do apontar (outros dedos fechados), a pinça do clique, que o Treino 3 confundia com `outro`: 992 amostras (aberta 166, punho 170, apontar 238, pinça 289, outro 129).
- `arquivo/treino2-features.csv`: as 2134 amostras do Treino 2 (2 pessoas), guardadas para reproduzir os números de [`docs/resultados.md`](../docs/resultados.md).

No app, o botão **Começar dataset novo** da Coleta faz o mesmo no celular: guarda o arquivo atual como `features-AAAAMMDD-HHMMSS.csv` e começa um vazio.

## Origem, licença e privacidade

- Fotos tiradas pela equipe e por voluntários, **com autorização**.
- As fotos **não vão para este repositório público** (estão no `.gitignore`). Se precisar compartilhar, use um link privado.
- O `features.csv` contém só coordenadas normalizadas da mão e pode ser versionado.
