# Como editar as cenas dos níveis

Abra a cena do nível pelo painel **FileSystem** do Godot.

| Nível | Cena |
|---|---|
| 1 | `res://src/levels/Level01.tscn` |
| 2 | `res://src/levels/Level02.tscn` |

Cada cena tem sua própria configuração de grid. Faça as alterações na cena do nível que você quer editar.

## Distância da câmera e enquadramento

Selecione o nó **CameraController** na árvore da cena.

- Em **Transform → Position → Y**, ajuste a distância entre a câmera e o planeta. O valor inicial é `100`.
- Em **Size**, ajuste o tamanho aparente do grid na tela. A câmera é ortográfica. Um valor menor aproxima o enquadramento e faz o grid aparecer maior. Para experimentar, mude de `1580` para `1300`.

## Dimensões do grid

Selecione o nó **GridBoard** e expanda o recurso **Config** no Inspector.

| Propriedade | O que muda |
|---|---|
| **Columns** | Número de colunas |
| **Rows** | Número de linhas |
| **Cell Size** | Tamanho de cada célula no mundo do jogo |
| **Blocked Cells** | Coordenadas das células onde o jogador não pode colocar peças |

Ao alterar as dimensões, confira **Blocked Cells**. As coordenadas começam em zero e continuam apontando para os mesmos índices depois do redimensionamento. Ajuste a lista se as células bloqueadas precisarem acompanhar a área do planeta.

## Como testar

1. Salve a cena com **Ctrl+S**.
2. Com a cena do nível aberta, pressione **F6**. Confira o enquadramento e coloque uma peça em uma célula livre. Clique na peça novamente para verificar se as setas de rotação reaparecem.
3. Para testar pelo fluxo do jogo, pressione **F5**. Conclua o nível 1, abra **Skill Tree → SELECT LEVEL** e selecione o nível 2. Na preparação, confira se o nível 2 começa com cinco naves e quatro barreiras.
