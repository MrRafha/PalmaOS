# ✋ PalmaOS

Uma interface própria para o celular, controlada **só pelo movimento das mãos**, pensada para ser usada dentro de um **óculos de realidade virtual do tipo Cardboard / VR Box**, aquele em que o celular serve de tela.

A câmera do celular enxerga a mão do usuário, um modelo treinado com dataset próprio reconhece a pose da mão e a interface responde: a ponta do indicador vira um cursor, a pinça é o clique e outros gestos voltam ou abrem o menu inicial.

Trabalho final da disciplina de **Dispositivos Móveis**: aprendizagem de máquina com Flutter e inferência local (offline).

## Em uma imagem

```text
 Câmera do celular ──► MediaPipe Hand Landmarker (21 pontos da mão)
                                 │
              ┌──────────────────┴──────────────────┐
              ▼                                     ▼
   Ponta do indicador (ponto 8)          42 features normalizadas
              │                                     │
              ▼                                     ▼
        Posição do cursor              Modelo próprio (MLP, TFLite)
              │                     aberta | punho | apontar | pinca | outro
              └──────────────┬──────────────────────┘
                             ▼
                   Máquina de estados de gestos
                             │
                             ▼
             Interface PalmaOS (tela normal ou modo óculos)
```

## Os dois modos

| | **Modo óculos** | **Modo suporte** |
|---|---|---|
| Onde fica o celular | Dentro do óculos VR | Num suporte a 30–50 cm do rosto |
| Câmera usada | Traseira (vê a mão à frente do usuário) | Frontal |
| Tela | Interface duplicada lado a lado (um lado por olho) | Normal |
| Papel no projeto | Experiência principal | Desenvolvimento, testes e fallback |

## Gestos (MVP)

| Gesto | Ação |
|---|---|
| ☝️ Apontar | Move o cursor (segue a ponta do indicador) |
| 🤏 Pinça | Clicar / selecionar |
| 🤏 Pinça segurada + mover | Rolar / arrastar |
| ✋ Mão aberta deslizando ⬅️ ➡️ | Trocar de página |
| ✋ Mão aberta segurada 1 s | Voltar |
| ✊ Punho segurado 1,5 s | Ir para o início |

Detalhes em [`docs/gestos.md`](docs/gestos.md).

## Documentação

| Documento | Conteúdo |
|---|---|
| [**Plano de implementação**](docs/plano-de-implementacao.md) | Roteiro por etapas, com tarefas e critérios de pronto |
| [Visão geral](docs/visao-geral.md) | Problema, proposta, o que o projeto é e o que não é |
| [Gestos](docs/gestos.md) | Vocabulário de gestos, cursor e máquina de estados |
| [Modo óculos](docs/modo-oculos.md) | Como funciona com o Cardboard, limitações e decisões |
| [Arquitetura](docs/arquitetura.md) | Stack, MVVM + Provider, fluxo de dados e pacotes |
| [Cronograma](docs/cronograma.md) | Etapas até a entrega e checklist da disciplina |
| [Riscos e limitações](docs/riscos.md) | O que pode dar errado e o plano B |

## Estrutura do repositório

```text
PalmaOS/
├── README.md
├── docs/                              # documentação do projeto
├── notebook/PalmaOS_Training.ipynb     # treino, avaliação e exportação TFLite
├── dataset/README.md                  # como coletar e organizar as fotos
├── trained_model/                     # model.tflite, labels.txt, feature_spec.json
└── app/                               # aplicativo Flutter (MVVM + Provider)
```

## Treinando o modelo

1. Abra `notebook/PalmaOS_Training.ipynb` no [Google Colab](https://colab.research.google.com/).
2. No **Passo 1**, ajuste `MODO`: `"imagens"` (envie `dataset.zip`), `"csv"` (envie `features.csv` gerado pelo app) ou `"demo"` (mãos sintéticas, só para testar o pipeline).
3. **Ambiente de execução → Executar tudo.**
4. Baixe `trained_model.zip` e copie o conteúdo para `trained_model/` e `app/assets/model/`.

## Status

- [x] Ideia aprovada pelo professor
- [x] Documentação inicial
- [x] Notebook de treino (validado com dados sintéticos)
- [ ] Coleta do dataset (câmera frontal e traseira)
- [ ] App: câmera + landmarks + classificador + tela de teste (câmera e galeria)
- [ ] App: interface PalmaOS, cursor e máquina de estados
- [ ] App: modo óculos
- [ ] Relatório e vídeo demonstrativo
