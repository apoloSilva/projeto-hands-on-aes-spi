# MiniSoC AES — Hands-on — RTL v1.0


Projeto da trilha de RTL Design para desenvolver um acelerador AES-128 com
interface SPI, memória compartilhada e técnicas de baixo consumo.


## Especificação


A arquitetura, a nomenclatura, as interfaces e o mapa de registradores seguem o
[DV_BlockGuide_MiniSoCAES_v1.0.0](docs/spec/DV_BlockGuide_MiniSoCAES_v1.0.0.pdf).

O planejamento e estado das tarefas está no [backlog](docs/backlog.md).




## Organização (semana 8)


| Pasta | Conteúdo |
| --- | --- |
| `rtl/` | Package, topo `minisoc_top` e módulos SPI/AES. |
| `sim/` |  Testbench.|
| `docs/` | Especificação, backlog e relatórios. |
| `synth/` | Síntese, reservada. |
| `fm/` | Verificação formal, reservada. |
| `upf/` | Intenção de potência, reservada. |
| `libs/` | Bibliotecas, reservada. |


## Executar testes das transformações (semana 8)


```bash
source /Tools/synopsys-scripts/snps.sh # Configura o ambiente

make syntax   # Análise dos arquivos SystemVerilog
make compile  # Compilação e elaboração
make run      # Execução da simulação
make clean    # Limpeza dos arquivos gerados
make synth    # Primeira síntese (WIP) — Semana 07
```


## Documentação


- [Especificação DV_BlockGuide_MiniSoCAES_v1.0.0](docs/spec/DV_BlockGuide_MiniSoCAES_v1.0.0.pdf)
- [Backlog](docs/backlog.md)
- [Relatório da semana 1](docs/reports/semana_01.md)
- [Relatório da semana 2](docs/reports/semana_02.md)
- [Relatório da semana 3](docs/reports/semana_03.md)
- [Relatório da semana 4](docs/reports/semana_04.md)
- [Relatório da semana 5](docs/reports/semana_05.md)
- [Relatório da semana 6](docs/reports/semana_06.md)
- [Relatório da semana 7](docs/reports/semana_07.md)
- [Relatório da semana 8](docs/reports/semana_08.md)
- [Microarquitetura v1.0](docs/architecture/microarquitetura_v1.0.md)




