# Missão Tabuada Espacial (Godot 4.2+)

Abrir: Godot > Importar > `project.godot` > F5.

## Ficheiros
- `main.gd`  – jogo, menus, definições, HUD de cockpit, controlos PC/toque, áudio gerado por código
- `env.gd`   – ambiente espacial 3D procedural (nebulosas, galáxias, estrelas, planetas com shader, luas, rochas, cometas)
- `main.tscn` – cena única (Node2D com `main.gd`)

## Exportar para Android
1. Editor > Gerir modelos de exportação (instalar os export templates da mesma versão do Godot).
2. Editor Settings > Export > Android: definir o caminho do Android SDK e do JDK.
3. Projeto > Exportar > Adicionar > Android. Ativar *Use Gradle Build* só se precisar de plugins.
4. Criar/seleccionar a keystore de debug (ou de release) e carregar em *Exportar APK*.
O projeto já vem com: renderer Compatibility, compressão ETC2/ASTC, orientação paisagem, ecrã sempre ligado, FPS limitado a 60.

## Onde ajustar a jogabilidade
Constantes no topo do `main.gd`: `MAX_FACTOR`, `SPEED_BASE`, `SPEED_PER_QUESTION`, `QUESTIONS_PER_LEVEL`, `START_LIVES`, `AUTHOR` (créditos).
Textos PT/EN: dicionário `I18N` no `main.gd` (para adicionar um idioma, acrescente uma 3.ª entrada por chave).
