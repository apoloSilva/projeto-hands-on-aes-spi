# Relatório da semana 08 — Síntese inicial

## 1. Introdução

Nesta semana, foi realizada a síntese inicial do `rtl-v1.0` do MiniSoC AES no Synopsys Design Compiler, com a biblioteca `saed32rvt_tt1p05v25c`. Nessa rodada, o PLL mock foi tratado como caixa-preta e `sys_clk` foi configurado com divisor `/1`.

Os períodos definidos no SDC foram 0,50 ns para `clk` e `sys_clk` em `/1`, 40,00 ns para `spi_sclk` e 5,00 ns para `mem_clk`. O orçamento de atraso externo máximo de entrada e saída é de 1,00 ns. As incertezas do SDC são de setup e correspondem a 10% de cada período.

## 2. Avisos e resultados da síntese

No processo de gerar a netlist em nível de portas, o script analisa e elabora os arquivos SystemVerilog, vincula o projeto à biblioteca de células (link), carrega o SDC e executa `compile_ultra -no_autoungroup`. O fluxo direciona os relatórios para `synth/reports/`.

As listagens abaixo pertencem à execução da primeira síntese, executada na semana 07.

### 2.1. `report_area.rpt`

| Indicador | Valor |
| --- | ---: |
| Portas contabilizadas no relatório | 3.326 |
| Redes | 173.193 |
| Total de células | 135.553 |
| Células combinacionais | 99.932 |
| Células sequenciais | 35.590 |
| Buffers e inversores | 11.896 |
| Macros e caixas-pretas com área contabilizada | 0 |
| Área combinacional | 279.488,006753 |
| Área de buffers e inversores, incluída na combinacional | 22.545,369386 |
| Área não combinacional | 236.642,635032 |
| Área total das células | 516.130,641786 |
| Área estimada de interconexão | 254.480,011428 |
| Área total estimada, com interconexão | 770.610,653214 |

A netlist dessa execução anterior contém 32.768 flip-flops de armazenamento da memória (`1.024 × 32`) e outros 32 no registrador de leitura. Juntos, correspondem a cerca de **92,2%** das 35.590 células sequenciais reportadas.

### 2.2. `report_power.rpt`

O Design Compiler estimou a potência de `minisoc_top` na execução anterior em `tt1p05v25c`, com tensão global de 1,05 V, `wire load model` no modo `enclosed` e esforço de análise `low`.

| Componente | Potência estimada na execução anterior, 11:36 |
| --- | ---: |
| Potência interna das células | 439,8172 mW |
| Potência de comutação das redes | 4,4106 W |
| **Potência dinâmica total** | **4,8504 W** |
| Potência de fuga | 58,6246 mW |
| **Potência total, incluindo fuga** | **4,9088 W** |

A comutação das redes representa cerca de **91% da potência dinâmica**. O script executa `report_power` sem carregar atividade de uma simulação representativa do AES, de modo que o dado serve como referência preliminar. A potência da execução das 14:22 permanece sem medição fornecida.

### 2.3. `report_timing.rpt`

O relatório de 14:22:25 é de atraso máximo (`-delay max`) e apresenta dez caminhos de setup por grupo. Os dados abaixo estabelecem a referência da síntese inicial para os testes desta revisão.

| Grupo | Ponto inicial | Ponto final | Chegada (ns) | Requerido (ns) | Slack (ns) |
| --- | --- | --- | ---: | ---: | ---: |
| `clk` | `start_toggle_ref_q_reg` | `start_toggle_ref_q_reg` | 0,58 | 0,42 | −0,16 |
| `sys_clk` | `u_minisoc_spi/reg_bank_reg[14][0]` | `u_minisoc_memory/rdata_reg[11]` | 5,57 | 0,42 | −5,15 |
| `spi_sclk` | `spi_mosi` | `u_minisoc_spi/rx_shift_q_reg[0]` | 21,21 | 35,97 | +14,76 |
| `mem_clk` | `mem_i_addr[3]` | `u_minisoc_memory/rdata_reg[11]` | 5,81 | 4,47 | −1,33 |

## 3. Correções aplicadas

### 3.1. RTL

| Arquivo | Alteração | Efeito |
| --- | --- | --- |
| `rtl/minisoc_spi/minisoc_spi.sv` | Seleção de leitura dividida em quatro grupos registrados. | A escrita no banco ganha um ciclo de `clk` e a resposta interna de leitura ganha dois. Os endereços, o frame SPI e as bordas de amostragem são preservados. |
| `rtl/minisoc_aes/minisoc_aes_top.sv` | Cálculo do próximo contador CTR em grupos de 8 bits. | O cálculo ocorre enquanto o bloco atual é processado, em vez de ser concluído entre duas bordas de clock. |

### 3.2. `minisoc_top.sdc`

Foram preservados os períodos de 0,50 ns, 40,00 ns e 5,00 ns, as incertezas e as exceções de timing. Apenas os atrasos externos foram reduzidos de 3 ns para 1 ns.

### 3.3. `synth.tcl`

Foi acrescentado apenas `minisoc_memory` à lista de módulos elaborados pela interface.

```tcl
set_app_var hdlin_sv_interface_only_modules {minisoc_pll_mock minisoc_memory}
```

## 4. Novos resultados

### 4.1. Verificação funcional

O novo RTL passou no testbench original.

### 4.3. Pior slack de cada grupo de clock

Os valores abaixo foram extraídos de `report_timing.rpt` e `report_timing_hold.rpt`, gerados pelo Design Compiler na rodada das 15:14:02.

| Grupo | Setup (ns) | Hold (ns) |
| --- | ---: | ---: |
| `clk` | −0,04 | +0,11 |
| `sys_clk` | −1,62 | +0,15 |
| `spi_sclk` | +14,80 | +0,07 |
| `mem_clk` | Sem caminhos reportados | Sem caminhos reportados |

Com a memória tratada como caixa-preta, o grupo `mem_clk` ficou sem caminhos nos relatórios de setup e hold.

## 5. Conclusão

A síntese inicial do Design Compiler estabeleceu a referência de setup. Na rodada final, as violações de setup em `clk` e `sys_clk` foram reduzidas para −0,04 ns e −1,62 ns, respectivamente. O fechamento de timing permanece pendente nesses dois grupos. A análise de timing da memória e de suas interfaces depende da integração de um modelo temporizado.

## Referências

1. **NIST.** *Recommendation for Block Cipher Modes of Operation: Methods and Techniques.* SP 800-38A, 2001. [Publicação](https://doi.org/10.6028/NIST.SP.800-38A).
2. **MiniSoC AES.** *DV_BlockGuide_MiniSoCAES*, v1.0.0. Seções 4.2, 6, 7, 8 e 9. [Especificação do projeto](../spec/DV_BlockGuide_MiniSoCAES_v1.0.0.pdf).
