# Cronograma

Entrega prevista para o fim de dezembro, com margem até meados de janeiro.

| Semana | Período | Entregas |
|---|---|---|
| 1 | 01–07/12 | Documentação, notebook validado, **coleta do dataset no modo suporte** (câmera frontal), primeiro treino com dados reais |
| 2 | 08–14/12 | App base: câmera, pontos da mão, classificador e **Laboratório do modelo** (classificar foto da câmera ou da galeria). Escolha do pacote de landmarks |
| 3 | 15–21/12 | Interface PalmaOS: tela inicial, cursor, máquina de estados, apps Galeria e Câmera. Modo de coleta gravando `features.csv` |
| 4 | 22–28/12 | **Modo óculos:** câmera traseira, coleta nessa perspectiva, retreino, tela duplicada lado a lado |
| 5 | 29/12–11/01 | Testes com usuários, ajuste de limiares e tempos, relatório, README final e vídeo |

Prioridade em caso de atraso: o **modo suporte completo** vem antes do modo óculos. O modo óculos é o diferencial, mas o checklist da disciplina é cumprido sem ele.

## Checklist da disciplina

| Item | Onde |
|---|---|
| Dataset com pelo menos três classes | 5 classes de pose da mão, [`dataset/`](../dataset/README.md) |
| Notebook com treinamento, validação e teste | [`notebook/PalmaOS_Training.ipynb`](../notebook/PalmaOS_Training.ipynb) |
| Curvas de accuracy e loss e matriz de confusão | Passos 9 e 10 do notebook |
| Modelo TFLite e arquivo de rótulos | `trained_model/model.tflite`, `labels.txt` |
| Aplicação Flutter com MVVM e Provider | [`app/`](../app/README.md), ver [arquitetura](arquitetura.md) |
| Câmera e galeria funcionais | Apps internos Câmera, Galeria e Laboratório |
| Demonstração de inferência offline | Todo o pipeline roda no aparelho |
| README com instruções | [`README.md`](../README.md) |
| Repositório GitHub com código e notebook | Este repositório |
| Vídeo demonstrativo no YouTube | Semana 5 |

## Questões para discussão (capítulo 11) que o projeto responde

- **Consistência do pré-processamento Python × Flutter:** seção "Consistência" em [arquitetura](arquitetura.md).
- **Classe desconhecida com pontuação alta:** classe `outro` e limiar de confiança, em [gestos](gestos.md).
- **Vantagens e limitações da inferência local:** funciona sem internet e é rápida, mas esquenta o aparelho e depende do hardware.
- **Melhorar a generalização:** divisão por pessoa, augmentation e normalização geométrica, no notebook.
