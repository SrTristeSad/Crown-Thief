# Crown Thief — O Ladrão de Coroas

RTS medieval de fantasia em 3D, desenvolvido em Godot 4.6+ e GDScript.

## Origem

Recuperação da revisão 3D exata que serviu de base ao projeto Dead-Harvest-2 antes da adaptação visual 2D.

- Snapshot: [Dead-Harvest-2 / 07a01d3](https://github.com/SrTristeSad/Dead-Harvest-2/commit/07a01d32817ee7e32a21a86a9a8ec9cca7e15148).
- Projeto original: [Banners of the Eight](https://github.com/base-games/banners-of-the-eight), revisão 6d8e8b4b3d0f7923a950fa81b7c7c4443dec9b78.
- Copyright original (c) 2026 Flakerim Ismani. Licença MIT preservada em LICENSE; documentação original em UPSTREAM_README.md.

## Executar

Abra project.godot no Godot 4.6+ e execute o projeto. A cena original do jogo é Node3D.

## Estado

A recuperação preserva scripts, cenas, mapas e recursos originais. Os adaptadores e a automação da migração 2D não fazem parte desta nova linha. Os pacotes KayKit e Kenney ainda precisam ser integrados e testados. Não há garantia de compilação ou compatibilidade gráfica até a validação no motor.

## Arte 3D — 0.1.1

O pacote complementar Crown_Thief_Art_0.1.1.zip foi preparado a partir dos oito pacotes CC0 enviados por Alex. Extraia na raiz do projeto (ao lado de project.godot), depois abra o Godot para importar os recursos. O pacote contém os avisos de licença originais e um manifesto SHA-256. Os arquivos binários não estão incorporados neste commit.

O adaptador scripts/data/crown_art.gd prefere a arquitetura KayKit para castelo, quartel, campo de arqueiros, mina, torre e plantação em Dardanor, Mirgath, Verdant e Sahanar. As outras quatro facções e o estábulo preservam a aparência original nesta etapa. O ajuste uniforme de escala mantém os modelos dentro da área de construção e sobre a fundação; as colisões e navegação originais permanecem inalteradas. Sem a arte instalada, o jogo usa os modelos originais.

Os dez personagens do pacote contêm dez clipes originais incorporados a cada malha (incluindo idle, caminhada, corrida e morte). Eles ainda não substituem as unidades em partida: faltam validar a montagem das armas, as orientações e as animações específicas de ataque. Os outros modelos Kenney e KayKit estão preparados para a próxima etapa, não ligados a mecânicas novas.

A validação automática está em .github/workflows/validate-crown-thief.yml.
