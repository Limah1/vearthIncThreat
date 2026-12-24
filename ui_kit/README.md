# Orbital UI Kit

## Instalação no Godot 4.7

Copie a pasta `ui_kit/` inteira para a raiz do projeto de destino e abra o projeto no editor para importar os SVGs. O kit usa os caminhos `res://ui_kit/…` e funciona sem autoloads.

Para aplicar o tema a uma tela, atribua `orbital.tres` à propriedade **Theme** do nó `Control` que contém a interface. Para aplicá-lo por padrão a todo o projeto, use **Project Settings → GUI → Theme → Custom**.

## Tema Orbital

Escolha uma variação em **Theme Type Variation** no Inspector.

| Controle | Variações |
| --- | --- |
| `Button` | `Alert`, `Compact`, `Complete`, `Maxed`, `Mission`, `Primary`, `Selected` |
| `Label` | `Caption`, `Chip`, `Credits`, `Eyebrow`, `Heading`, `Readout`, `Secondary` |
| `ProgressBar` | `Critical`, `Shield` |

O tema usa `SystemFont` com Bahnschrift, Roboto e DejaVu Sans, nessa ordem de preferência. Os pesos são 500 para texto e 700 para destaque. A aparência tipográfica varia conforme as fontes disponíveis no sistema. Para padronizá-la entre plataformas, use uma fonte distribuída com seu projeto nos recursos de fonte do tema.

## Componentes

- **Confirmação por espera** em `hold_to_confirm.gd`. Carregue o script com `preload()`, instancie com `HoldToConfirm.new(botao)` e conecte `confirmed` à ação. O componente começa ao pressionar o botão, aceita início manual por `begin()` e usa `duration_seconds = 1.5` por padrão. Conecte a ação ao sinal `confirmed` para que ela aguarde a confirmação.
- **Opções** em `options_panel.tscn`. Use `set_values(volume, fullscreen, reduced_flashes = false)` para preencher os controles e `focus_default()` para focar o volume depois de exibir o painel. O volume vai de 0 a 1. Ative `show_reduced_flashes` para mostrar a opção de reduzir flashes. Conecte `volume_changed(value)`, `fullscreen_toggled(enabled)`, `reduced_flashes_toggled(enabled)` e `back_requested()` conforme as ações do seu jogo.
- **Pausa** em `pause_panel.tscn`. Use `show_pause_menu()` e `show_options()` para alternar a tela, `is_showing_options()` para consultar a tela atual e `options_panel` para acessar o painel de opções. Conecte `resume_requested()`, `restart_requested()`, `quit_requested()` e `options_opened()` no código que controla o jogo. Esse código também é responsável por controlar a pausa da árvore e aplicar ou salvar preferências. Para manter o menu interativo com a árvore pausada, defina **Process → Mode** como **When Paused** ou **Always** no painel ou no controlador que o contém.

## Demonstração

Abra `res://ui_kit/demo.tscn` no editor e pressione **F6**. Experimente soltar **Hold to confirm** antes de 1,5 segundo e depois mantê-lo pressionado até a confirmação. Abra **Open pause menu**, altere as opções, volte e retome para ver os valores na tela inicial. A demonstração mantém as opções em memória e exibe as ações solicitadas em um indicador de status.
