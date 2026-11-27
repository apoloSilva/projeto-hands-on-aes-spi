# Backlog - MiniSoC AES (RTL Design Track)

Planejamento atualizado conforme o cronograma revisado em 27/10/2026 e o **Block Guide - MiniSoC AES**, v1.0.0. O projeto tem 13 semanas de entrega, com encerramento em 29/01/2027 e recesso de 21/12/2026 a 03/01/2027. A Semana 1 permanece registrada conforme o backlog anterior; as Semanas 2 a 13 seguem o novo cronograma.

## Regras de acompanhamento

- Atualizar o estado das tarefas no início de cada semana e registrar bloqueios e dúvidas para o acompanhamento com o instrutor.

- Versionar cada entrega no repositório Git em branch ou tag identificada pela semana, acompanhada de `docs/reports/semana_XX.md` com atividades, resultados, problemas e próximos passos.

- Versionar scripts e relatórios de lint, síntese, equivalência e UPF. Marcar uma entrega como concluída somente após atender ao critério de aceite correspondente.

- Seguir o **Block Guide** para as interfaces de topo, nomes de módulos e sinais, SPI, mapa de registradores e modelo de programação. Registrar divergências ou ambiguidades como issues e encaminhá-las ao instrutor.

- Registrar defeitos do verificador parceiro como issues com cenário e evidência; classificá-los e acompanhar as correções no backlog. Compartilhar as tags `rtl-v1.0`, `rtl-v1.1` e `rtl-v2.0` nas semanas previstas.

## Semana 1 - Kick-off, estudo e ambiente

| Tarefa | Critério de conclusão | Estado |
| ----------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- | ------------------------ |
| Estudar AES e SPI. | Estudo do AES com base na FIPS-197 e do SPI, incluindo modos de operação, polaridade e fase de clock, registrado no relatório. | Concluída. |
| Estudar a arquitetura-base do sistema de topo. | Blocos, interfaces de topo e fluxo de configuração e dados resumidos no relatório. | Resumo registrado. |
| Preparar o repositório, os scripts e as ferramentas. | Repositório estruturado, scripts definidos e simulador e lint configurados. | Concluída. |
| Validar o exemplo mínimo. | Repositório clonável em ambiente limpo e compilação, lint e simulação executáveis com um único comando. | Simulação  concluída. |
| Preparar o backlog inicial e o relatório da semana. | Planejamento das 15 semanas e relatório de estudo, atividades, resultados, problemas e próximos passos disponíveis no repositório. | Concluída. |

## Semana 2 - Desafio: SubBytes e ShiftRows (entrega 30/10/2026)

| Tarefa | Critério de conclusão | Estado |
| --------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| Implementar`minisoc_aes_sbox`. | Entrada e saída de 8 bits, lógica combinacional correspondente às 256 entradas da S-box da FIPS 197. |  Aprovado. |
| Implementar`minisoc_aes_sub_bytes`. | Estado de 128 bits transformado por 16 instâncias da S-box, respeitando a ordem dos bytes do**Block Guide**. |  Aprovado. |
| Implementar`minisoc_aes_shift_rows`. | Reordenação combinacional dos 16 bytes conforme a representação de estado da FIPS 197: byte 0 em`[127:120]`, byte 15 em `[7:0]`, `r = n mod 4` e `c = n div 4`. |  Aprovado. |
| Criar testbench autoverificável. | Comparar as 256 entradas da S-box com tabela independente e conferir SubBytes e ShiftRows com os estados intermediários do Apêndice B da FIPS 197, pelo menos nas rodadas 1 e 10. Um único comando executa os testes com PASS. |  Aprovado. |
| Ler as seções 1 a 3 e 8 do**Block Guide** e registrar dúvidas. | Lista de dúvidas e ambiguidades incluída no relatório`docs/reports/semana_02.md`. |  Aprovado. |
| Entregar RTL, testes e relatório da semana. | RTL dos três módulos, testbench e relatório versionados; lint sem erros. |  Aprovado. |

**Opcional:** implementar e testar InvSubBytes e InvShiftRows como transformações inversas. Isso não substitui os critérios obrigatórios acima.

## Semana 3 - Microarquitetura e transformações de rodada (entrega 06/11/2026)

| Tarefa | Critério de conclusão | Estado |
| ------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------- |
| Elaborar o documento de microarquitetura v1.0. | Diagrama dos blocos internos, interfaces entre módulos e fluxo de configuração e dados registrados em`docs/architecture/`, seguindo os nomes, interfaces de topo, mapa de registradores e protocolo SPI definidos pelo **Block Guide**. | Aprovado. |
| Definir a microarquitetura do AES. | Escolha do datapath e da estratégia de execução das rodadas justificada; FSM de`minisoc_aes_top` e sequência de processamento de blocos descritas no documento. | Aprovado. |
| Definir a comunicação entre domínios de clock e a sequência de reset. | Sincronização por toggle do frame completo entre`spi_sclk` e `clk`, relação com `sys_clk` e liberação do reset do domínio do AES após o lock do PLL descritas; dúvidas de CDC registradas. | Aprovado. |
| Implementar MixColumns, InvMixColumns e AddRoundKey. | Transformações diretas e inversas de um estado de 128 bits funcionando com a ordem dos bytes definida na FIPS 197 e conferidas com valores intermediários do Apêndice B. | Aprovado. |
| Criar testes autoverificáveis. | Testes das transformações diretas e inversas executáveis por um comando, com comparação automática aos valores intermediários dos Apêndices B e lint sem erros. | Aprovado. |
| Entregar RTL, documento e relatório da semana. | Documento de microarquitetura, RTL, testes e`docs/reports/semana_03.md` versionados com atividades, resultados, problemas e próximos passos. | Aprovado. |

## Semana 4 - Expansão de chave e datapath AES-128 (entrega 13/11/2026)

| Tarefa | Critério de conclusão | Estado |
| --- | --- | --- |
| Implementar `minisoc_aes_key_exp`. | Gerar as 11 chaves de rodada do AES-128 e justificar a escolha entre expansão pré-computada e sob demanda. | Aprovado. |
| Implementar `minisoc_aes_dp`. | Cifrar e decifrar um bloco de 128 bits. | Aprovado. |
| Testar com vetores da FIPS 197. | Os resultados de cifragem e decifragem conferem com os vetores de referência. | Aprovado. |
| Entregar RTL e testbench. | RTL e testbench entregues, com lint sem erros. | Aprovado. |

## Semana 5 - SPI front-end e PLL mock (entrega 20/11/2026)

| Tarefa | Critério de conclusão | Estado |
| --- | --- | --- |
| Implementar `minisoc_spi`. | SPI Mode 0, MSB-first, `spi_sclk` de até 25 MHz e frames de 40 bits. Escrita em uma transação e leitura em duas. | Aguardando avaliação. |
| Implementar a comunicação entre domínios de clock. | Eventos de recepção (RX) e de retorno de leitura (TX) sincronizados por toggle entre `spi_sclk` e `clk` (`clk_ref` no RTL). | Aguardando avaliação. |
| Implementar o banco de registradores. | Mapa de registradores conforme o **Block Guide**, com acesso de leitura e escrita aos 13 registradores R/W e proteção contra escrita em `AES_STATUS`, `VERSION` e `SYSTEM_STATUS`. | Aguardando avaliação. |
| Implementar e integrar `minisoc_pll_mock`. | Referência de 2 GHz. Habilitação e seleção de `/1`, `/2`, `/4` e `/8` por `SYSTEM_CONTROL`, indicação de lock em `SYSTEM_STATUS` e liberação de `sys_clk` após o lock. | Aguardando avaliação. |
| Executar o testbench autoverificável de integração. | Verificar a escrita e a leitura por SPI dos registradores R/W, a proteção contra escrita dos registradores somente leitura e a liberação de `sys_clk` após o lock nos quatro divisores. Medir o período de saída em cada configuração. | Aguardando avaliação. |
| Entregar RTL, testbench e relatórios. | RTL, testbench e relatório da semana versionados. Relatório de lint sem erros e com avisos justificados. | Aguardando avaliação. |



## Semana 6 - AES engine e memória compartilhada (entrega 27/11/2026)

| Tarefa | Critério de conclusão | Estado |
| --- | --- | --- |
| Implementar `minisoc_memory`. | Memória síncrona de porta única com 1024 palavras de 32 bits, sem reset funcional e com acesso exclusivo definido por `MEM_SEL_AES`. | Aguardando avaliação. |
| Implementar `minisoc_aes_top`. | Capturar a configuração em um `START` válido, ler quatro palavras por bloco e gravar o resultado nas mesmas posições da memória (**in-place**). Atualizar `BUSY`, `DONE`, `ERROR` e `BLOCKS_DONE`. | Aguardando avaliação. |
| Implementar os modos ECB, CBC e CTR. | Cifragem e decifragem conferem com o modelo de referência nos três modos. | Aguardando avaliação. |
| Testar o processamento de blocos e as configurações inválidas. | Testar 1, 2 e 256 blocos. Verificar `ERROR` para `NUM_BLOCKS` fora de 1 a 256 ou `MODE` reservado. | Aguardando avaliação. |
| Documentar as limitações da v1.0. | Registrar PCBC, CFB e OFB como limitações conhecidas da v1.0 e comunicá-las ao verificador parceiro. | Aguardando avaliação. |
| Entregar RTL, testes e relatório da semana. | RTL da memória e do engine, modelo de referência, vetores, testbench, script de execução e `docs/reports/semana_06.md` versionados. Lint sem erros. | Aguardando avaliação. |

## Cronograma e entregas - Semanas 5 a 13

| Semana / entrega | Atividades e entregável | Critério de conclusão | Estado |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------- |
| **5 - 20/11/2026** | **SPI front-end e PLL mock.** Implementar `minisoc_spi`, banco de registradores e `minisoc_pll_mock`. SPI Mode 0, MSB-first, frame de 40 bits, escrita em uma transação e leitura em duas; transferir frame por toggle entre `spi_sclk` e `clk`. Testar os registradores e o lock nos quatro divisores do PLL. | Registradores R/W escritos e lidos por SPI; registradores de leitura protegidos contra escrita; PLL libera`sys_clk` após lock em /1, /2, /4 e /8; testbench e relatório de lint entregues, sem erros e com avisos justificados. | Aguardando avaliação. |
| **6 - 27/11/2026** | **AES engine e memória compartilhada.** Implementar `minisoc_memory` (1024 x 32 bits, porta única síncrona, sem reset funcional e posse exclusiva por `MEM_SEL_AES`) e `minisoc_aes_top` (captura da configuração, leitura e escrita **in-place**, status). Implementar inicialmente ECB, CBC e CTR nos dois sentidos; testar 1, 2 e 256 blocos, além de configurações inválidas. Registrar PCBC, CFB e OFB como limitações conhecidas da v1.0 e comunicá-las ao verificador parceiro. | Modos implementados conferem com modelo de referência;`ERROR` para `NUM_BLOCKS` fora de 1..256 ou `MODE` reservado; RTL, vetores e testbench entregues; lint sem erros. | Aguardando avaliação. |
| **7 - 04/12/2026** | **Integração e RTL v1.0.** Implementar `minisoc_top` com as interfaces CLK, RESET, SPI e MEMORY DATA exatamente como especificadas. Integrar reset do domínio AES após lock, testar o fluxo completo dos 14 passos do modelo de programação e analisar CDC entre os domínios. Entregar `rtl-v1.0` ao verificador parceiro. | Fluxo memória → configuração SPI → lock → START → DONE → leitura do resultado funciona; interfaces compatíveis com o**Block Guide**; lint e CDC documentados, sem violação de CDC sem justificativa; tag `rtl-v1.0` criada. | Pendente. |
| **8 - 11/12/2026** | **Síntese inicial.** Preparar SDC para `clk`, `sys_clk`, `spi_sclk` e `mem_clk`, incluindo grupos assíncronos; tratar PLL mock e memória como caixas-pretas ou macros conforme orientação do instrutor. Sintetizar a v1.0 e produzir netlist e baseline de área, timing e potência estimada. | Síntese sem erros e sem latches não intencionais; timing atendido nas frequências definidas pelo instrutor ou plano de correção documentado; scripts, SDC, netlist e relatório versionados. | Pendente. |
| **9 - 18/12/2026** | **Equivalência formal.** Preparar Formality com RTL v1.0, netlist, bibliotecas, SVF e tratamento coerente de PLL e memória. Executar match/verify, investigar divergências e registrar exercício de alteração intencional. | Fluxo executável por script; equivalência confirmada; pontos sem correspondência ou sem verificação justificados; relatório de causas e resultados entregue. | Pendente. |
| **Recesso - 21/12/2026 a 03/01/2027** | Sem entregas. Issues eventualmente abertas pelo verificador parceiro entram na triagem da Semana 10. | Não se aplica. | Planejado. |
| **10 - 08/01/2027** | **Fechamento funcional e RTL v1.1.** Implementar PCBC, CFB e OFB; corrigir e classificar issues do verificador parceiro; testar os seis modos; repetir síntese e equivalência formal. Entregar `rtl-v1.1` ao verificador. | Seis modos conferem com modelo de referência; issues tratadas; equivalência entre RTL v1.1 e sua netlist confirmada; tag, testes e relatórios entregues. | Pendente. |
| **11 - 15/01/2027** | **Arquitetura de energia e UPF.** Definir atividade, modos e domínios de potência, blocos always-on, tabela de estados, isolamento, retenção e sequência de desligamento/religamento. Escrever UPF, verificar estaticamente e simular transição power-aware; apresentar defesa curta. | Arquitetura aprovada pelo instrutor; UPF sem erros na verificação estática; simulação mostra corrupção no domínio desligado e isolamento correto; documento, UPF e relatórios entregues. | Pendente. |
| **12 - 22/01/2027** | **Baixo consumo e RTL v2.0.** Implementar controlador e sequência de power gating, integrar comandos/status; aplicar clock gating com células ICG e outras técnicas aprovadas. Testar transições de energia e entregar `rtl-v2.0` ao verificador parceiro para regressão funcional. | Funcionalidade v1.1 preservada; transições corretas em simulação power-aware, com isolamento e retenção; tag, testes e relatório das técnicas entregues. | Pendente. |
| **13 - 29/01/2027** | **Síntese low power e encerramento.** Sintetizar v2.0 com UPF e clock gating, comparar área, timing e potência por modo com a Semana 8, verificar equivalência RTL × netlist low power, consolidar documentação/issues e apresentar o projeto. | Síntese com UPF sem erros; ganhos e custos quantificados e justificados; simulação, síntese, formal e UPF reproduzíveis por scripts; relatório comparativo, relatório de equivalência, release final e apresentação entregues. | Pendente. |

## Arquivos a entregar por semana

Os caminhos abaixo formam um checklist de organização do repositório. Os nomes de `minisoc_top.sv`, `minisoc_aes_top.sv`, `minisoc_aes_dp.sv`, `minisoc_aes_key_exp.sv`, `minisoc_spi.sv`, `minisoc_memory.sv` e `minisoc_pll_mock.sv` seguem o **Block Guide**. Os nomes de testbenches, scripts, submódulos e relatórios de ferramenta são sugestões: se o repositório já usa outros nomes, mantenha-os e indique no relatório como executar cada entrega. Arquivos existentes podem ser atualizados, sem criar cópias a cada semana. Além dos arquivos, cada entrega deve estar identificada por branch ou tag da semana.

| Semana | Arquivos e artefatos a incluir na entrega |
| ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **2** | `rtl/minisoc_aes/minisoc_aes_sbox.sv`, `rtl/minisoc_aes/minisoc_aes_sub_bytes.sv`, `rtl/minisoc_aes/minisoc_aes_shift_rows.sv`; testbench em `tb/`; comando ou script de simulação; `docs/reports/semana_02.md` com resultado dos testes, lint e dúvidas sobre o **Block Guide**. |
| **3** | Documento de microarquitetura em`docs/architecture/` (por exemplo, `microarquitetura_v1.0.0.md`); RTL de MixColumns, AddRoundKey, InvSubBytes, InvShiftRows e InvMixColumns em `rtl/minisoc_aes/` (em arquivos próprios ou agrupados nos módulos já existentes); testbench unitário em `tb/`; script de execução e resultados de lint; `docs/reports/semana_03.md`. |
| **4** | `rtl/minisoc_aes/minisoc_aes_key_exp.sv`, `rtl/minisoc_aes/minisoc_aes_dp.sv`; testbench e vetores de cifra e cifra inversa em `tb/`; script de simulação, resultado de lint e `docs/reports/semana_04.md`. |
| **5** | `rtl/minisoc_spi/minisoc_spi.sv`, `rtl/minisoc_pll/minisoc_pll_mock.sv`; testbench de SPI, registradores e PLL em `sim/minisoc_top_tb.sv`; script de simulação, relatório de lint e `docs/reports/semana_05.md`. |
| **6** | `rtl/minisoc_mem/minisoc_memory.sv`, `rtl/minisoc_aes/minisoc_aes_top.sv`; testbench de engine e memória em `tb/`; modelo de referência e vetores em `tb/` ou `models/`; script de execução, resultado de lint e `docs/reports/semana_06.md`. |
| **7** | `rtl/minisoc_top.sv` e RTL integrado; testbench de ponta a ponta em `tb/` (por exemplo, `minisoc_top_tb.sv`); scripts e relatórios de lint e CDC; `docs/reports/semana_07.md`; tag `rtl-v1.0` compartilhada com o verificador parceiro. |
| **8** | SDC e script de síntese em`synth/`; netlist sintetizada e relatórios de área, timing e potência em `synth/`; `docs/reports/semana_08.md`. Registrar no relatório como PLL mock e memória foram tratados na síntese. |
| **9** | Script do Formality e arquivos de configuração em`fm/`, usando o SVF gerado na síntese; relatório de match/verify e diagnóstico em `fm/`; `docs/reports/semana_09.md`. Manter identificados o RTL v1.0 e a netlist da Semana 8 usados na comparação. |
| **10** | RTL atualizado dos modos PCBC, CFB e OFB em`rtl/minisoc_aes/`; testes dos seis modos, modelo de referência e vetores atualizados em `tb/` ou `models/`; netlist e relatórios de nova síntese em `synth/`; script e relatório de equivalência em `fm/`; `docs/reports/semana_10.md`; tag `rtl-v1.1`. |
| **11** | Documento de arquitetura de energia em`docs/architecture/`; arquivo UPF e relatórios de verificação estática e simulação power-aware em `upf/`; testbench ou sequência de estímulos em `tb/`; `docs/reports/semana_11.md`. |
| **12** | RTL atualizado com controlador de energia, power gating e clock gating em`rtl/`; UPF atualizado em `upf/` quando necessário; testes de transições em `tb/`; relatório de simulação power-aware e descrição das técnicas aplicadas; `docs/reports/semana_12.md`; tag `rtl-v2.0` para regressão do verificador parceiro. |
| **13** | Scripts, netlist e relatórios da síntese low power em`synth/`; scripts e relatório de equivalência em `fm/`; UPF final e relatórios power-aware em `upf/`; relatório comparativo baseline × low power, documentação consolidada, apresentação final e `docs/reports/semana_13.md`; tag ou release final. |

O artigo técnico é uma entrega condicionada à viabilidade e pode ser concluído após o encerramento; não é critério de aceite da Semana 13.