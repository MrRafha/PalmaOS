# Visão geral

## O problema

Um óculos de realidade virtual do tipo Cardboard é a forma mais barata de ter uma experiência imersiva: basta um celular e um óculos de papelão ou plástico. O problema é a **interação**. Com o celular dentro do óculos não dá para tocar na tela, e o que sobra é um botão magnético ou um controle Bluetooth vendido à parte, quando existe.

Fora do óculos, a mesma limitação aparece em situações do dia a dia: mãos sujas na cozinha, uma apresentação a distância, ou alguém que simplesmente não pode tocar no aparelho.

## A proposta

O **PalmaOS** é uma interface própria para o celular que dispensa o toque. A câmera do aparelho acompanha a mão do usuário, um modelo de aprendizagem de máquina treinado no projeto reconhece a pose da mão, e a interface responde:

- a ponta do indicador controla um **cursor**;
- a **pinça** clica;
- outros gestos voltam, trocam de página ou abrem o menu inicial.

Tudo roda **no próprio aparelho, sem internet**.

## O que o projeto é (e o que não é)

O nome brinca com a ideia de um "sistema operacional", mas o PalmaOS é um **app Flutter que funciona como um shell**: uma interface completa, com tela inicial e apps internos, rodando por cima do Android. Ele não substitui o sistema do celular.

Nesse ambiente o usuário tem os **apps internos** do PalmaOS, todos controlados por gestos:

| App interno | Função | Requisito da disciplina |
|---|---|---|
| Galeria | Ver as fotos do aparelho | Galeria funcional |
| Câmera | Tirar foto por gesto | Câmera funcional |
| Laboratório do modelo | Classificar uma foto da câmera ou da galeria e ver a probabilidade de cada gesto | Inferência offline demonstrável |
| Coleta | Gravar amostras rotuladas para o dataset (`features.csv`) | Dataset próprio |
| Arquivos (se der tempo) | Navegar por pastas | — |

Abrir apps Android de terceiros fica **fora do MVP**: quando o PalmaOS vai para segundo plano, o Android corta o acesso à câmera e o controle por gestos se perde (ver [riscos](riscos.md)).

## Público e casos de uso

- **Usuário de óculos VR barato** que quer navegar sem controle.
- **Uso sem toque** com o celular num suporte: cozinha, apresentação, acessibilidade.
- **Demonstração acadêmica** de visão computacional e ML embarcado no celular.

## Onde está o aprendizado de máquina

| Etapa | O que é | Treinado no projeto? |
|---|---|---|
| Detectar os 21 pontos da mão | MediaPipe Hand Landmarker | Não, é um extrator pronto |
| Classificar a pose da mão | MLP sobre as 42 features normalizadas | **Sim, com dataset próprio** |
| Transformar poses em comandos | Máquina de estados no app | Não é ML, é lógica do app |

Classificar os pontos da mão, em vez da foto inteira, deixa o modelo independente de fundo e iluminação, pequeno (dezenas de KB) e rápido o bastante para rodar a cada frame.
