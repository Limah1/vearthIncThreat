# Terminal orbital

No editor, **F5** abre a campanha pelo `bootstrap.tscn`. A exportação com `vearth_release` abre a [sala do terminal](menu_sala.tscn) diretamente. A [tela de melhorias da campanha](../skill_tree.tscn) usa a mesma sala, herdada da [cena original](menu.tscn).

A ficha e o tom de pele persistem em `user://terminal_sala.cfg`. Cada derrota da campanha substitui a ficha e registra a tag anterior com `FAILED` na lousa. A lousa mostra as seis derrotas mais recentes. As cenas de teste usam uma ficha temporária.

## Roteiro manual da campanha

1. Pressione **F5**. Na preparação, selecione uma defesa disponível, gire com **A/D** e posicione. Em uma missão com naves, abra **Patrulha** e confirme o modo com **✓**.
2. Segure **Iniciar onda** por menos de 1,5 segundo e solte. O alarme deve parar sem iniciar o combate. Depois complete a confirmação.
3. Durante a onda, confira o indicador da Terra. Use **Esc** para abrir a pausa, entre em **Opções** e retome o combate.
4. No relatório, confira abates e créditos. Em caso de vitória, confira também o bônus. Abra **Melhorias**.
5. Arraste a árvore, use a roda e procure um módulo com **Ctrl+F**. Teste uma compra disponível e confira o saldo nos dois visores. Com a busca em foco, **Esc** limpa o campo. Fora dela, **Esc** coloca o foco em **Missões**.
6. Segure **Missões** por 1,5 segundo. Confira as missões liberadas e volte à árvore para conferir a compra. Retorne à lista e segure a missão escolhida por 1,5 segundo para abrir a preparação.

## Cenas de teste

Abra a cena no editor e pressione **F6**. F5 segue a inicialização normal da campanha.

| Cena | Como abrir a árvore | Como sair |
| --- | --- | --- |
| [TesteSkillTree](../../../TesteSkillTree.tscn) ou [skill_tree_test](../skill_tree_test.tscn) | Abre direto com 2.500 créditos e sem compras. **Zerar melhorias** restaura o saldo, a seleção e o enquadramento. | **Voltar** abre a central do terminal. |
| [TesteGrid](../../../TesteGrid.tscn) | Na preparação, pressione **F12** e escolha **Abrir árvore**. | **Reiniciar teste** ou **Voltar** recarrega a preparação com as melhorias compradas. |
| [AreaPlaytest](../../levels/AreaPlaytest.tscn) | Use o mesmo atalho. A sessão começa com 10.000 créditos para experimentar a expansão. | Reinicie para ver o novo limite da área de construção. |
| [MassEnemyPlayable5000](../../prototypes/mass_enemies/MassEnemyPlayable5000.tscn) | Use o mesmo atalho na cena executada diretamente pelo editor. | Reinicie para voltar ao cenário de inimigos em massa. |

Nos testes de combate a árvore também pode ser aberta pelo resultado da onda. Com a busca em foco, **Esc** limpa a busca primeiro. Fora da busca, **Esc** e **X** têm a mesma ação de **Voltar**. Reiniciar recarrega a cena e pode descartar posições ainda não salvas. As compras do teste ficam separadas do progresso da campanha.

## Melhorias no monitor

- Arraste o mapa à esquerda com o botão esquerdo, direito ou central. Um clique esquerdo seleciona um módulo. A ficha e o preço à direita permanecem fixos.
- A roda aproxima ou afasta no ponto do cursor. Os botões – e + ajustam o zoom pelo centro. Clique na porcentagem ou pressione 0 para centralizar a seleção a 100%. Tudo enquadra a árvore.
- Use Ctrl+F ou clique no campo de busca. A busca aceita o nome original e o rótulo em português, sem distinguir maiúsculas ou acentos. Use Enter ou F3 para avançar e Shift+Enter ou Shift+F3 para recuar. Tab mantém a busca e devolve o foco à árvore. Esc no campo limpa a busca.
- As setas percorrem os módulos. Com o campo sem foco, Enter, a tecla física Confirmar e o botão de compra acionam a mesma compra pelo UpgradeManager. O cadeado indica pré-requisitos pendentes. O destino de **Voltar** depende da cena, conforme os roteiros acima.

## Ajustes de arte

- Em Hardware, Wear controla manchas e desgaste. CRT Strength controla a intensidade inicial do efeito no monitor. O ajuste no menu Opções vale durante a sessão do terminal.
- O filtro em `crt.gdshader` atua só no visor. A curvatura e a conversão das coordenadas do mouse usam o mesmo valor BEND em `console.gd`.
- O sprite em Raster/Earth usa 96 quadros de 224 por 166 pixels em `orbit.png`. O menu exibe seis quadros por segundo.
- As luzes Blue, Sodium e GlassLight controlam os reflexos no gabinete. A opção de redução de flashes desativa a faixa móvel do CRT, estabiliza a chuva e mantém o alerta amarelo contínuo.
- O GLB deriva da prévia Vearth. Para uma nova exportação mantenha as unidades do espaço de autoria e os nomes Teclado, Visor_1bit, Tecla_0 a Tecla_39, Voltar, Confirmar, Operador_E, Operador_D e Manga. A animação procedural usa a ponta do indicador como pivô.

## Partida

No terminal isolado, selecione uma missão liberada e segure Enter, o botão de confirmação do controle ou o botão vermelho por 1,5 segundo. Na preparação, segure **Iniciar onda** por 1,5 segundo. O alarme começa ao pressionar o botão e para se você soltar antes da confirmação. Após a confirmação, as portas fecham quando o alarme termina. A onda começa com as portas fechadas.

`warning.mp3` é o arquivo tithuh-warning-545568.mp3 fornecido pelo usuário. A arte de `doors.png` veio da prévia do Vearth.

## Onde ajustar a interface

O [tema compartilhado](vearth_theme.gd) define placas, contraste, foco, teclas, caixas de seleção e medidores. A preparação e a campanha usam as cenas existentes. Veja o [PRD de gameplay](../../../documentation/gameDoc/VeathTec_PRD.md) para o fluxo e as regras de posicionamento.

| Etapa | Cenas | Responsabilidade |
| --- | --- | --- |
| Preparação | [GridCombatPrototype](../../prototypes/grid_combat/GridCombatPrototype.tscn) | Painel da missão, peças, rotação, patrulha e confirmação da onda em `CanvasLayer/GridPrototypeUI`. |
| Combate | [hud](../hud.tscn) | Integridade da Terra e alerta crítico. O componente isolado [unit_health_bar](../unit_health_bar.tscn) permanece fora das estruturas. |
| Pausa | [in_game_pause](../in_game_pause.tscn) | Janela de pausa e opções de volume, tela cheia e redução de flashes. |
| Resultado | [pause_overlay](../pause_overlay.tscn) | Relatório da onda, bônus de vitória e acesso às melhorias. |
| Melhorias e missões | [skill_tree](../skill_tree.tscn) e [mission_select](../mission_select.tscn) | A campanha usa `use_campaign_terminal`. A árvore anterior com [upgrade_slot_ui](../upgrade_slot_ui.tscn) permanece disponível para a cena de configuração. |
| Uso interno | [debug_menu](../debug_menu.tscn) e [preparation_footer](../preparation_footer.tscn) | Manutenção com F12 e rodapé das fases antigas. |

[GridCombatLevel](../../levels/GridCombatLevel.tscn) herda a preparação de GridCombatPrototype. As fases [Level01](../../levels/Level01.tscn) a [Level10](../../levels/Level10.tscn) e AreaPlaytest herdam essa base. TesteGrid instancia o protótipo diretamente. Faça a mudança na origem e revise apenas os ajustes locais de cada fase.

O rodapé separado pertence ao fluxo antigo de [Level1](../../levels/Level1.tscn) e [Level2](../../levels/Level2.tscn). Os painéis de [MassEnemyArena](../../prototypes/mass_enemies/MassEnemyArena.tscn), [MassEnemyFoundation](../../prototypes/mass_enemies/MassEnemyFoundation.tscn) e [demo](../../../ui_kit/demo.tscn) servem a medições ou demonstrações e podem ficar por último.

