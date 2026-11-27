# Relatório da semana 06 — AES engine e memória compartilhada

## 1. Introdução

Durante a semana 06, foram implementados o acesso à memória compartilhada e o processamento de múltiplos blocos pelo AES Engine A configuração chega ao AES por SPI, enquanto os blocos de entrada e os resultados passam pela interface `MEMORY DATA`.

O topo integra o SPI, o PLL, o AES e a memória. A memória armazena os blocos, e o engine monta cada bloco, executa a operação AES e grava o resultado nos endereços de origem.

As atividades seguem o backlog da semana 06 e as seções 4.2, 6, 7, 8 e 9 do *Block Guide — MiniSoC AES*, v1.0.0 [2].

 [`minisoc_top.sv`](../../rtl/minisoc_top.sv) · [`minisoc_memory.sv`](../../rtl/minisoc_mem/minisoc_memory.sv) · [`minisoc_aes_top.sv`](../../rtl/minisoc_aes/minisoc_aes_top.sv)


## 2. Integração entre SPI, PLL e AES

### 2.1. Clocks e reset interno

Como na semana 5, o banco de registradores SPI opera com o clock de referência `clk_ref` no módulo SPI.  Já o AES opera com `sys_clk` derivado do PLL mock e liberado após a lógica de lock.

Em [`minisoc_top.sv`](../../rtl/minisoc_top.sv), o sinal `rst_release_n` resulta da combinação `rst_n & o_locked`. Quando essa condição é atendida, a cadeia `rst_sync` aguarda `RESET_RELEASE_CYCLES` bordas de subida de `sys_clk` para colocar `rst_sys_n` em nível alto. Se o reset global for ativado ou o PLL perder o lock, a cadeia é zerada de forma assíncrona.

### 2.2. Transferência do comando START

O banco SPI definido em  [`minisoc_spi.sv`](../../rtlminisoc_spi/minisoc_spi.sv)  gera `aes_control[1] = 1` por um ciclo do clock de referência. Com o PLL em `/8`, esse pulso dura 500 ps, enquanto as bordas de subida de `sys_clk` estão separadas por 4 ns. Para transferir o comando, o topo converte o pulso em uma mudança de nível de `start_toggle_ref_q`.

Sabendo que `clk_ref` possui um perídodo de até 8 vezes maior que o perído de `sys_clk` (PLL em `/8`), para transferir o comando sem perda, o topo converte o pulso em uma mudança de nível de `start_toggle_ref_q` que é entã entrege ao engine em `aes_control_sys[0]` por meio de um sincronizador de pulsos, similar ao que foi feito para a lógica de CDC em [`minisoc_spi.sv`](../../rtlminisoc_spi/minisoc_spi.sv) 


## 3. Memória compartilhada

### 3.1. Organização e interface

A memória possui 1024 palavras de 32 bits em uma única porta síncrona. Na borda de subida do clock, `wr_en = 1` grava `wdata` no endereço `addr`. Com `wr_en = 0`, a RAM atualiza `rdata` com a palavra lida. Durante uma escrita, `rdata` mantém o valor da última leitura. O conteúdo inicial é indefinido e a memória não possui reset funcional.

Cada bloco AES ocupa quatro endereços consecutivos. A palavra de menor endereço corresponde aos bits `[127:96]` do bloco, e a de maior endereço corresponde aos bits `[31:0]`.  

### 3.2. Seleção do proprietário da memória

O campo `MEM_SEL_AES`, no bit 0 de `SYSTEM_CONTROL`, seleciona a origem do clock, do endereço, do dado de escrita e do `wr_en` da porta única.

**Tabela 1 — Seleção do proprietário da memória compartilhada.**

| `MEM_SEL_AES` | Proprietário | Clock da memória |
|---|---|---|
| `0` | Interface externa `MEMORY DATA` | `mem_clk` |
| `1` | AES Engine | `sys_clk` |
 

**Figura 2 — Seleção do acesso à memória compartilhada.**

## 4. Implementação do AES Engine

### 4.1. Captura da configuração e controle da operação

Em `ST_IDLE`, a FSM recebe `START` e captura a chave, o IV, o contador inicial, o número de blocos, o modo e a direção da operação. Em `ST_CHECK`, verifica se `NUM_BLOCKS` está entre 1 e 256, se `MODE` pertence à faixa definida pelo *Block Guide* e se o PLL está em lock. Uma configuração inválida sinaliza `ERROR`. 

### 4.2. Leitura e escrita in-place

O endereço da memória é formado por `{blocks_done_q[7:0], word_q}`. `blocks_done_q` identifica o bloco atual, e `word_q` seleciona uma de suas quatro palavras.

Em `ST_READ_BLOCK`,  `mem_rdata` é atualizada em uma borda de subida de `sys_clk`. Na borda seguinte, o AES captura o dado em `memory_block_q` e avança `word_q`. O sinal `read_pending_q` distingue essas duas etapas. .

Em `ST_WRITE_BLOCK`, `mem_we` fica ativo e a RAM grava uma palavra a cada borda de subida. 

### 4.3. Modo ECB (`MODE = 3'b000`)

Em ECB, cada bloco é processado de forma independente. O datapath recebe diretamente `memory_block_q`, e sua saída é gravada nas posições originais. O bit `DECRYPT` seleciona a cifragem AES ou a transformação inversa.

![Cifragem e decifragem no modo ECB](<images_sem_06/aes_ecb.png>)

**Figura 4 — Modo ECB. (a) Cifragem. (b) Decifragem.**

### 4.4. Modo CBC (`MODE = 3'b001`)

O registrador `cbc_chain_q` recebe `cfg_iv` ao capturar `START`. Para os blocos seguintes, ele guarda o bloco cifrado anterior.


- Na **cifragem**, `ST_LOAD_STATE` carrega o resultado do XOR entre o bloco em claro e `cbc_chain_q`. O AES cifra esse valor. Em `ST_WRITE_BLOCK`, a saída do AES é gravada na memória e, na quarta escrita, também é registrada em `cbc_chain_q`.
- Na **decifragem**, `ST_LOAD_STATE` carrega diretamente o bloco cifrado. O resultado do AES inverso é combinado por XOR com `cbc_chain_q` antes de ser escrito. Na quarta escrita, o valor que atualiza `cbc_chain_q` vem de `memory_block_q`, que conserva o bloco cifrado original durante a sobrescrita da RAM.

![Cifragem e decifragem no modo CBC](<images_sem_06/aes_cbc.png>)

**Figura 5 — Modo CBC. Cifragem na parte superior e decifragem na parte inferior.**


### 4.5. Modo CTR (`MODE = 3'b101`)

O engine registra `cfg_iv` em `iv_q` e `cfg_counter` em `counter_q` ao capturar `START`. Para cada bloco, o datapath executa a cifragem AES sobre `iv_q ^ {64'b0, counter_q}`, conforme a seção 8.2 de [2]. A saída do AES é combinada por XOR com o bloco lido da memória. O resultado é gravado nas posições de origem e o contador é incrementado após a quarta escrita.

A cifragem e a decifragem CTR usam o AES direto. Com o mesmo IV e o mesmo contador inicial, aplicar o XOR novamente recupera os dados em claro.

![Cifragem e decifragem no modo CTR](<images_sem_06/aes_ctr.png>)

**Figura 6 — Modo CTR. (a) Cifragem. (b) Decifragem.**

## 5. Verificação funcional

O testbench autoverificável instancia `minisoc_top` e configura o sistema por meio do mestre SPI. O mestre opera com `clk_ext` de 250 MHz e SCLK de 25 MHz. O PLL foi configurado em `/2`, com `sys_clk` de 1 GHz. [`minisoc_top_tb.sv`](../../sim/minisoc_top_tb.sv)

A sequência principal de testes usa um único bloco `initial`, com três escopos `begin/end` executados em ordem.



**1. AES Engine e escrita in-place na memória (`teste_aes_engine_memory`)**

O testbench carrega dois blocos pela interface `MEMORY DATA`, configura a cifragem ECB por SPI e envia `START` após a liberação do AES. Ao término da operação, devolve o acesso à memória à interface externa e compara as oito palavras nos endereços originais com os resultados esperados.

No status final, o teste verifica `DONE = 1`, `BUSY = 0`, `ERROR = 0` e `BLOCKS_DONE = 2`.

![Cifragem ECB de dois blocos e escrita in-place no Verdi](<images_sem_06/verdi_teste_1.png>)

**Figura 7 — Cifragem ECB de dois blocos e escrita in-place na memória.**

**2. Cifragem e decifragem em ECB, CBC e CTR (`teste_modos`)**

O testbench executa seis casos, com dois blocos por caso. Para cada modo, cifra os blocos em claro e compara a saída com os vetores cifrados de referência. Na decifragem, usa esses vetores como entrada e verifica se os blocos em claro são recuperados. Nos dois sentidos, a comparação é feita nos endereços originais.

Os vetores de ECB e CBC foram conferidos no CrypTool com AES-128 e sem preenchimento. Para CTR, o CrypTool em modo ECB foi usado para cifrar os blocos formados pelo XOR entre o IV e o contador estendido com zeros para 128 bits. O XOR dessas saídas com os blocos em claro produziu os valores esperados no testbench.

![Cifragem e decifragem em ECB, CBC e CTR no Verdi](<images_sem_06/verdi_teste_2.png>)

**Figura 8 — Cifragem e decifragem nos modos ECB, CBC e CTR.**

**3. Quantidade de blocos e configurações inválidas (`teste_blocos_e_configuracoes`)**

O testbench executa a cifragem ECB com **1, 2 e 256 blocos**. Para cada quantidade, confere `BLOCKS_DONE` e compara o resultado em todos os endereços usados. O caso de 256 blocos ocupa as 1024 palavras da memória, do endereço 0 ao 1023.

Após a última operação válida, o testbench envia os comandos com configurações inválidas e lê `AES_STATUS` por SPI.

**Tabela 3 — Configurações inválidas verificadas.**

| `NUM_BLOCKS` | `MODE` | Motivo da rejeição |
|---:|:---:|---|
| `0` | `000` | Quantidade abaixo do mínimo. |
| `257` | `000` | Quantidade acima do máximo. |
| `1` | `110` | Modo reservado. |
| `1` | `111` | Modo reservado. |

Para os quatro casos, o valor esperado de `AES_STATUS[11:0]` é `12'h006`. O bit `ERROR` indica a rejeição, `DONE` permanece ativo desde a última operação válida, e `BUSY` e `BLOCKS_DONE` ficam em zero.

![Verificação da quantidade de blocos e das configurações inválidas no Verdi](<images_sem_06/verdi_teste_3.png>)

**Figura 9 — Verificação da quantidade de blocos e da rejeição de configurações inválidas.**

Os três escopos registraram `PASS` na simulação integrada no Verilator.
 
## 6. Conclusão

A semana 06 estabeleceu o fluxo de processamento *in-place* do AES sobre a memória síncrona de porta única. A verificação integrada confirmou a cifragem e a decifragem em ECB, CBC e CTR, o processamento de 1, 2 e 256 blocos em ECB e a rejeição das quatro configurações inválidas exercitadas.

O registro das formas de onda e o fechamento do lint ficam como pendências da entrega. PCBC, CFB e OFB ficam registrados como limitações da versão inicial, conforme o backlog.

## Referências

1. **NIST.** *Advanced Encryption Standard (AES).* FIPS 197, atualização de 2023. [DOI 10.6028/NIST.FIPS.197-upd1](https://doi.org/10.6028/NIST.FIPS.197-upd1).
2. **MiniSoC AES.** *DV_BlockGuide_MiniSoCAES*, v1.0.0. Especificação do projeto.