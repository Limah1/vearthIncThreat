# Upgrades do jogo

Os IDs são únicos e seguem o formato `DA_<Nome>_T<n>`, com a numeração a partir de `T0`. Os nomes exibidos podem se repetir. Os custos estão em créditos, na ordem de compra de cada nível.

## Árvore principal

A [configuração da árvore](../../src/resources/skill_trees/MainSkillTreeConfig.tres) tem 16 nós e três raízes disponíveis desde o início. Cada filho é revelado após comprar o primeiro nível do nó imediatamente acima.

```text
Turret Damage
├── Turret Range
│   └── Laser Turret
│       └── Laser Cooldown
└── Turret Fire Rate
    └── Turret Miner
        └── Mine Radius

Planet HP
└── Barriers
    ├── Turret Quantity
    │   └── Deployment Area
    └── Rotating Barrier
        └── Ally Ships

Cursor Damage
├── Cursor Radius
└── Cursor Speed
```

`Deployment Area` é liberado após o primeiro nível de `Turret Quantity`. Depois da compra, a expansão entra em vigor na preparação das fases com combate na grade, a partir da fase 6. Na primeira ativação, o tamanho da visão ortográfica aumenta em 150 unidades ao longo de 2,5 segundos.

### Upgrades da árvore

| Upgrade          | ID                                | Efeito descrito no recurso                                                                 | Nível máx. | Custo por nível |
| ---------------- | --------------------------------- | ------------------------------------------------------------------------------------------ | ---------: | --------------- |
| Turret Damage    | `DA_DefenseBlasterDamage_T0`      | +1 de dano por nível aos projéteis do Defense Blaster.                                     |          3 | 80 / 380 / 1100 |
| Turret Range     | `DA_TurrentRange_T0`              | +15% do alcance base do Defense Blaster por nível, até +30%.                               |          2 | 120 / 380       |
| Laser Turret     | `DA_UnlockLaserTurret_T0`         | Libera uma torreta laser cujo feixe atinge o primeiro inimigo na linha por até 5 segundos. |          1 | 650             |
| Laser Cooldown   | `DA_LaserCooldownReduction_T0`    | Reduz a recarga da torreta laser em 2 segundos por nível, de 10 para até 6 segundos.       |          2 | 400 / 800       |
| Turret Fire Rate | `DA_DefenseBlasterAttackSpeed_T0` | +10% de velocidade de disparo do Defense Blaster por nível.                                |          3 | 120 / 300 / 650 |
| Turret Miner     | `DA_UnlockTurretMiner_T0`         | Libera duas torretas mineiras. As minas armam após 3 segundos e explodem ao contato.       |          1 | 600             |
| Mine Radius      | `DA_MinerRadius_T0`               | +10 unidades no raio de explosão das minas por nível, até 30.                              |          2 | 300 / 650       |
| Planet HP        | `DA_PlanetHP_T0`                  | +15 PV máximos do planeta por nível.                                                       |          3 | 70 / 180 / 400  |
| Barriers         | `DA_BarrierQTD_T0`                | +2 barreira com suporte para torreta por nível.                                            |          3 | 100 / 220 / 420 |
| Turret Quantity  | `DA_TurretAmmount_T0`             | +2 Defense Blaster por nível. Cada unidade precisa de um suporte livre.                    |          3 | 150 / 350 / 750 |
| Deployment Area  | `DA_GridExpansion_T0`             | Aumenta em 20% a área circular de posicionamento de barreiras e naves.                     |          1 | 850             |
| Rotating Barrier | `DA_RotBarrier_T0`                | Libera uma barreira rotativa com quatro suportes para torretas.                            |          1 | 850             |
| Ally Ships       | `DA_AllyShipsQtd_T0`              | Libera duas naves aliadas com rotas de patrulha personalizáveis.                           |          1 | 1200            |
| Cursor Damage      | `DA_ClickDamage_T0`               | +1 de dano por nível aos acertos manuais e automáticos do cursor.                            |          3 | 90 / 280 / 650  |
| Cursor Radius      | `DA_ClickRadius_T0`               | +3 unidades no raio do cursor por nível.                                                     |          3 | 90 / 200 / 400  |
| Cursor Speed       | `DA_ClickSpeed_T0`                | +20% na frequência de ataques automáticos do cursor por nível.                               |          2 | 100 / 250       |

## Upgrades fora da árvore principal

O [catálogo de recursos](../../src/resources/upgrades) também contém estes nove upgrades.

| Upgrade              | ID                  | Efeito descrito no recurso                                       | Nível máx. | Custo por nível |
| -------------------- | ------------------- | ---------------------------------------------------------------- | ---------: | --------------- |
| Barriers T1          | `DA_BarrierQtd_T1`  | +2 barreira por nível, até 4 adicionais.                         |          2 | 80 / 80         |
| Cursor Damage x3      | `DA_ClickDamage_T1` | Multiplica o dano do cursor por 3.                               |          1 | 5               |
| Cursor Damage x3      | `DA_ClickDamage_T2` | Multiplica o dano do cursor por 3.                               |          1 | 20              |
| Cursor Radius         | `DA_ClickRadius_T1` | +20% no raio do cursor.                                          |          1 | 7               |
| Cursor Radius         | `DA_ClickRadius_T2` | +20% no raio do cursor.                                          |          1 | 18              |
| Cursor Speed         | `DA_ClickSpeed_T1`  | +5% na velocidade de ataque do cursor.                                     |          1 | 7               |
| Planet Fortification | `DA_PlanetHP_T1`    | +15 PV máximos do planeta por nível.                             |          2 | 180 / 270       |
| Laser Damage         | `DA_LaserDamage_T0` | Aumenta o dano da torreta laser de 10 para 15 por segundo.       |          1 | 150             |
| Rotating Barrier     | `DA_RotBarrier_T1`  | Acrescenta duas barreiras rotativas ao inventário de preparação. |          1 | 1300            |
