# Relatório da semana 07 — Integração e RTL v1.0


## 1. Introdução


Durante a semana 07, foi concluída a integração funcional do MiniSoC AES. O módulo `minisoc_top` reúne a interface SPI, o PLL mock, o AES Engine e a memória compartilhada. A configuração e os comandos são enviados por SPI, enquanto os blocos de entrada e os resultados passam pela interface `MEMORY DATA`.


A verificação exercitou o fluxo de ponta a ponta, desde a carga dos dados na memória até a leitura dos resultados após a cifragem e a decifragem. As atividades seguem o modelo de programação do *Block Guide — MiniSoC AES*, v1.0.0 [2].


Foi criada a tag `rtl-v1.0` para identificar a versão do RTL validada funcionalmente na semana 07.


![Diagrama geral da microarquitetura v1.0 do MiniSoC AES](../architecture/microarquitetura_v1.0.png)


**Figura 1 — Integração do SPI, do PLL, do AES Engine e da memória compartilhada em rtl-v1.0.**


## 2. Integração do MiniSoC AES


### 2.1. Clocks, reset e transferência do START


O testbench usa `clk_ext` de 250 MHz para o mestre SPI, que gera SCLK de 25 MHz. O clock de referência do topo opera a 2 GHz. Nos testes da semana 07, o PLL mock foi configurado em `/1`, com `sys_clk` de 2 GHz.


O sinal `rst_release_n` combina o reset global `rst_n` com a indicação de lock do PLL. Após o lock, a cadeia `rst_sync` libera `rst_sys_n` depois de duas bordas de subida de `sys_clk`. O reset global ou a perda de lock volta a colocar o domínio do AES em reset.


Na interface SPI, os eventos de recepção do frame e de disponibilização da resposta são transferidos por mudança de nível (*toggle*) entre SCLK e o clock de referência. O banco de registradores gera `START` em `aes_control[0]` por um ciclo do clock de referência.


### 2.2. Memória compartilhada e fluxo de programação


A memória possui uma porta síncrona e armazena 1024 palavras de 32 bits. Cada bloco AES ocupa quatro endereços consecutivos, começando pela palavra mais significativa. O resultado é gravado nos mesmos endereços ocupados pelo bloco de entrada, em uma operação *in-place*.


O bit `MEM_SEL_AES`, em `SYSTEM_CONTROL`, seleciona o proprietário da porta. As trocas de posse são feitas com o AES ocioso e sem acesso externo em andamento [2].


**Tabela 1 — Seleção do proprietário da memória compartilhada.**


| `MEM_SEL_AES` | Proprietário | Clock da memória |
|:---:|---|---|
| `0` | Interface externa `MEMORY DATA` | `mem_clk` |
| `1` | AES Engine | `sys_clk` |


## 3. Modos de operação


Nesta revisão, as constantes `MODE_ECB`, `MODE_CBC` e `MODE_CTR` são declaradas em `minisoc_pkg.sv`. O AES Engine seleciona, conforme o modo e a direção, o dado de entrada do datapath e o resultado a gravar na memória.


## 4. Verificação funcional


Os testes de quantidade de blocos e de rejeição de configurações inválidas foram realizados na semana 06 e estão documentados em [semana_06](semana_06.md).


### 4.1. Modelo de programação no testbench


1. Aplicar o reset global, configurar o divisor do PLL e aguardar o lock para a liberação do reset interno.
2. Carregar os blocos de entrada pela interface `MEMORY DATA`, com a memória sob a posse do mestre externo.
3. Programar por SPI a chave, a quantidade de blocos e, conforme o modo, o IV e o contador.
4. Transferir a posse da memória ao AES Engine e escrever o modo, a direção e o bit `START` em `AES_CONTROL`.
5. Consultar `AES_STATUS` para verificar a conclusão e o estado da operação.
6. Devolver a posse da memória à interface externa e ler o resultado nos endereços de origem.


### 4.2. Testbench da semana 07


O testbench da semana 07 executa a cifragem e a decifragem em ECB, CBC e CTR a partir de um arquivo de texto. A sequência de testes está em `sim/minisoc_top_tb.sv`, e as tarefas de acesso à memória, configuração por SPI e leitura de arquivos estão em `sim/minisoc_top_tb_tasks.svh`.
 


Para cada modo, `run_aes_case` carrega a entrada na memória e comanda o AES. A chamada seguinte a `read_mem` grava o resultado cifrado byte a byte no arquivo correspondente. Esse arquivo é usado na decifragem, e os 23 blocos recuperados são comparados com os blocos do texto original, incluindo o preenchimento.


![Resultados da simulação no VCS para ECB, CBC e CTR](imagens_sem_06/resultados_semana_07.png)


**Figura 2 — Resultados da simulação funcional no VCS para ECB, CBC e CTR.**


## 5. Conclusão


A `rtl-v1.0` está pronta para entrega funcional ao verificador parceiro. Os testes confirmaram o funcionamento integrado das interfaces SPI e `MEMORY DATA`, o controle do PLL e do reset, a transferência de posse da memória e a cifragem e decifragem em ECB, CBC e CTR.


## Referências


1. **NIST.** *Recommendation for Block Cipher Modes of Operation: Methods and Techniques.* SP 800-38A, 2001. [Publicação](https://doi.org/10.6028/NIST.SP.800-38A).
2. **MiniSoC AES.** *DV_BlockGuide_MiniSoCAES*, v1.0.0. Seções 4.2, 6, 7, 8 e 9. [Especificação do projeto](../spec/DV_BlockGuide_MiniSoCAES_v1.0.0.pdf).





