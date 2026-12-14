# Campanha de 30 minutos

A meta para a primeira vitória na missão 10 é de 28 a 33 minutos. O orçamento reserva 21 minutos para as dez ondas, 5 para posicionamento, 2 para compras e resultados e 2 para novas tentativas. O cronômetro do HUD mede só o combate. Use um cronômetro externo para a campanha completa.

## Missões

| Fase | Missão | Inimigos | HP | Alvo | Máximo de créditos |
|---|---|---:|---:|---:|---:|
| 1 | First Contact | 200 | 1–3 | 1min00 | 240 |
| 2 | Turning Tide | 500 | 3–6 | 1min15 | 360 |
| 3 | Thick Carapace | 800 | 4–7 | 1min30 | 480 |
| 4 | Swarm Clusters | 1.300 | 5–8 | 1min45 | 600 |
| 5 | Twin Fronts | 1.800 | 6–9 | 2min00 | 720 |
| 6 | Pendulum | 2.500 | 7–10 | 2min15 | 900 |
| 7 | Encirclement | 3.200 | 8–11 | 2min30 | 1.080 |
| 8 | Swarm Surge | 4.100 | 9–12 | 2min45 | 1.260 |
| 9 | Elite Vanguard | 5.000 | 10–13 | 3min00 | 1.440 |
| 10 | Last Stand | 6.100 | 11–14 | 3min00 | 1.800 |

A campanha tem 25.500 inimigos. O aumento por fase segue os pares +300, +500, +700 e +900, chegando a +1.100 na última missão. A partir da segunda missão, os limites de HP aumentam em uma unidade por fase.

### Variantes

- Verde, leve (60%). Tem o HP mínimo da fase e tamanho padrão.
- Âmbar, volátil (25%). Tem HP intermediário e tamanho 15% maior. Ao ser eliminada diretamente, causa dano igual ao próprio HP máximo às larvas em um raio de 130 unidades. Eliminações indiretas dão créditos e não geram explosões em cadeia.
- Violeta, pesada (15%). Tem o HP máximo da fase, tamanho 35% maior e velocidade 14% menor.

As proporções são probabilidades a cada nascimento. Mire em larvas âmbar cercadas de verdes para abrir espaço antes de concentrar o dano nas violetas.

### Créditos

O saldo de combate é a parte inteira de `wave_credit_budget × eliminações ÷ total_enemies`. O jogo calcula a diferença no saldo acumulado a cada eliminação. Na missão 2, eliminar 250 de 500 inimigos rende 150 créditos. Eliminar todos rende 300. Sobreviver à onda concede mais 20% sobre os créditos de combate, com arredondamento por missão. A derrota preserva os créditos de combate. A defesa perfeita exige vida cheia e todas as eliminações e tem o mesmo multiplicador de vitória.

Cada node filho aparece após comprar o primeiro rank do pai. Com créditos suficientes, você pode comprar todos os ranks em sequência, mesmo sem vencer uma missão. As vitórias liberam as próximas fases. Há 15 nodes, 33 ranks e 13.280 créditos em compras. Sem repetir fases, o máximo é de 7.080 antes da final e 8.880 após a campanha. Esses valores cobrem cerca de 53% e 67% do custo da árvore, respectivamente.

## Ajustes no Godot

- Em `src/resources/levels/`, edite `wave_duration_seconds` para a duração pretendida e `wave_cleanup_seconds` para reservar o tempo de chegada dos últimos inimigos. A onda acaba quando todas as ameaças foram resolvidas. A reserva é uma estimativa.
- Ajuste `spawn_interval_seconds` para concentrar ou dispersar os pulsos. A quantidade total permanece em `total_enemies`. O campo `wave_pattern` escolhe os setores. Com `swarm_variants` ativo, use pelo menos três valores de vida em `enemy_hp_range` para diferenciar as variantes. Mantenha `wave_credit_budget` constante ao alterar o tamanho do enxame para preservar a renda máxima.
- A curva de pressão compartilhada está em `src/core/spawner.gd`, na constante `WAVE_CURVE`. Cada ponto representa a fração do tempo de geração e a fração acumulada de inimigos.
- Em `src/resources/upgrades/`, defina os preços em `rank_costs` na ordem de compra. O grafo fica em `src/resources/skill_trees/MainSkillTreeConfig.tres`.

## Primeira sessão de calibração

1. Se já existir progresso, feche o jogo, abra a pasta de dados do projeto pelo menu Projeto do Godot e guarde uma cópia dos arquivos `save_game.json` e `grid_combat_layouts.json`. Para uma sessão do zero, renomeie os originais temporariamente com a extensão `.bak`, sem substituir backups existentes.
2. Pressione F5 e inicie o cronômetro ao selecionar First Contact. Posicione as quatro barreiras e torretas, ajuste os cones e inicie a onda. Não use os atalhos de depuração.
3. Ao terminar cada tentativa, registre missão, vitória ou derrota, tempo de combate, eliminações, saldo, vida restante e compras. Inclua derrotas no tempo total.
4. Após vencer a primeira onda, entre na árvore. Turret Damage, Planet HP e Ring Damage custam 80, 70 e 90 créditos. Confira se a próxima missão começa com a defesa anterior e se é possível editá-la.
5. Pare o cronômetro em Campaign Complete. Se a duração estiver fora da meta, compare tempo de combate, preparação e repetições antes de mudar o preço das melhorias.
6. Para voltar ao progresso anterior, feche o jogo, guarde os arquivos da sessão de calibração à parte e restaure os nomes originais dos backups.

As cenas `tests/skill_tree_config_test.tscn`, `tests/level_progression_test.tscn` e `tests/advanced_turrets_test.tscn` podem ser abertas individualmente e executadas com F6. Consulte a aba Saída do Godot. O benchmark de economia usa apenas equipamento inicial e serve para comparar ondas sem upgrades. Os resultados históricos de duas fases não medem a campanha atual.
