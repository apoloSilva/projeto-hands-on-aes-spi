# Relatório da semana 05 — Integração e verificação funcional do SPI e PLL


## 1. Introdução


Durante a semana 05 foram desenvolvidos o front-end SPI ([`minisoc_spi.sv`](../../rtl/minisoc_spi/minisoc_spi.sv)), a lógica de transferência entre domínios de clock (CDC), o banco de registradores e o módulo [`minisoc_pll_mock.sv`](../../rtl/minisoc_pll/minisoc_pll_mock.sv). Também foram realizadas a integração entre o SPI e o PLL e a verificação desses módulos por meio do testbench autoverificável [`minisoc_top_tb.sv`](../../sim/minisoc_top_tb.sv).


As atividades seguem os critérios de aceite do backlog e as seções 4, 5, 6 e 11 do *Block Guide - MiniSoC AES*, v1.0.0 [2].


## 2. Lógica de CDC


### 2.1. Transferência entre domínios de clock


O front-end SPI opera em Mode 0 (CPOL = 0 e CPHA = 0) [3], com ordem MSB-first e frequência de `spi_sclk` de até 25 MHz. O sinal MOSI é amostrado na borda de subida do clock serial e o MISO é atualizado na borda de descida (REQ-SPI-01 e REQ-SPI-02 de [2]).


A lógica de CDC transfere o frame de 40 bits recebido no domínio de `spi_sclk_w` para o domínio de `clk_ref`, no qual opera o banco de registradores. No sentido inverso, o dado de leitura de 32 bits é transferido do banco para o domínio de `spi_sclk_w`.


### 2.2. Sincronização de eventos por toggle


O sinal `rx_toggle_q` muda de nível lógico ao término do recebimento de um frame SPI. Ele passa pela cadeia de flip-flops `rx_sync_q`, acionada por `clk_ref`. No caminho TX, cada solicitação de leitura altera `tx_toggle_q`, cuja sincronização é realizada pela cadeia `tx_sync_q`, acionada por `spi_sclk_w` durante as transações.


Uma operação XOR entre os dois últimos estágios de flip-flops (*N−1* e *N−2*) detecta tanto a transição de 0 para 1 quanto a de 1 para 0. A Figura 1 apresenta o princípio de funcionamento do sincronizador utilizado nos dois caminhos.


![Sincronizador de eventos por toggle nos caminhos RX e TX](images/cdc_pulse_synchronizer.png)


**Figura 1 — Sincronizador de pulsos/eventos por toggle.**.


No caminho RX, na borda de `clk_ref` em que o XOR vale 1, o bloco copia `rx_shift_q` para `rx_frame_ref_q` e ativa `rx_frame_valid_q` por um ciclo, indicando ao banco de registradores que há um novo frame disponível. No caminho TX, quando o XOR vale 1, o bloco copia o payload de `tx_data_ref_q` para `tx_data_spi_q` e ativa `tx_load_valid_q`. Esse sinal permanece em 1 até `spi_cs_n` voltar ao nível alto.


No frame de retorno, `tx_load_valid_q` é ativado na oitava borda de subida de `spi_sclk_w`, alinhando a resposta aos 32 bits finais do frame.


A análise estrutural de CDC, incluindo os pressupostos de estabilidade dos dados, ainda está prevista para a etapa de integração da semana 07.


## 3. Banco de registradores


### 3.1. Estrutura do frame SPI


Cada registrador possui 32 bits e é selecionado por um endereço SPI de 6 bits. O formato de 40 bits é definido pela seção 5.2 de [2].


```text
39          38:33   32      31:0
+-----------+-------+-------+--------------------------------+
| RWb       | ADDR  | RSV   | DATA[31:0]                     |
+-----------+-------+-------+--------------------------------+
   1 bit      6 bit   1 bit              32 bit
```


**Figura 2 — Estrutura do frame de comunicação SPI.**


| Campo | Bits | Descrição |
|---|---|---|
| RWb | 39 | 0 = WRITE. 1 = READ request. |
| ADDR | 38:33 | Endereço de 6 bits do registrador SPI. |
| RSV | 32 | Reservado. Deve ser enviado como 0. |
| DATA | 31:0 | Payload de 32 bits para escrita. Ignorado durante o READ request. |


### 3.2. Mapa de registradores


A Tabela 1 descreve os 16 registradores definidos na seção 6 de [2].


**Tabela 1 — Mapa de registradores do MiniSoC AES.**


| Endereço | Registrador (especificação) | Acesso | Atribuição (RTL) | Descrição |
|---|---|---|---|---|
| `0x00` | `KEY0` | R/W | `cfg_key[127:96] = reg_bank[6'h00]` | Primeira palavra da chave AES de 128 bits. |
| `0x01` | `KEY1` | R/W | `cfg_key[95:64] = reg_bank[6'h01]` | Segunda palavra da chave AES. |
| `0x02` | `KEY2` | R/W | `cfg_key[63:32] = reg_bank[6'h02]` | Terceira palavra da chave AES. |
| `0x03` | `KEY3` | R/W | `cfg_key[31:0] = reg_bank[6'h03]` | Quarta palavra da chave AES. |
| `0x04` | `IV0` | R/W | `cfg_iv[127:96] = reg_bank[6'h04]` | Primeira palavra do vetor de inicialização de 128 bits. |
| `0x05` | `IV1` | R/W | `cfg_iv[95:64] = reg_bank[6'h05]` | Segunda palavra do vetor de inicialização. |
| `0x06` | `IV2` | R/W | `cfg_iv[63:32] = reg_bank[6'h06]` | Terceira palavra do vetor de inicialização. |
| `0x07` | `IV3` | R/W | `cfg_iv[31:0] = reg_bank[6'h07]` | Quarta palavra do vetor de inicialização. |
| `0x08` | `COUNTER_HI` | R/W | `cfg_counter[63:32] = reg_bank[6'h08]` | Parte superior do contador inicial usado no modo CTR. |
| `0x09` | `COUNTER_LO` | R/W | `cfg_counter[31:0] = reg_bank[6'h09]` | Parte inferior do contador inicial usado no modo CTR. |
| `0x0A` | `NUM_BLOCKS` | R/W | `num_blocks = reg_bank[6'h0A]` | Quantidade de blocos de 128 bits a processar, de 1 a 256. |
| `0x0B` | `AES_CONTROL` | R/W | `aes_control = reg_bank[6'h0B]` | Controla o AES pelos campos START, DECRYPT e MODE. |
| `0x0C` | `AES_STATUS` | R | `reg_bank[6'h0C] <= aes_status` | Recebe do AES os campos BUSY, DONE, ERROR e BLOCKS_DONE. |
| `0x0D` | `VERSION` | R | `reg_bank[6'h0D] <= VERSION` | Identifica a versão do front-end, inicializada no reset. |
| `0x0E` | `SYSTEM_CONTROL` | R/W | `system_control = reg_bank[6'h0E]` | Define a posse da memória, a habilitação do PLL e seu divisor. |
| `0x0F` | `SYSTEM_STATUS` | R | `reg_bank[6'h0F] <= {31'b0, o_locked}` | Informa o estado de lock do PLL no bit 0. |
| `0x3F` | `NOP` | — | Endereço sem operação no banco | Reservado para a fase de retorno de uma leitura SPI. |


### 3.3. Operações de leitura e escrita


O banco decodifica o frame recebido em `reg_rwb`, `reg_addr` e `reg_wdata` após a transferência do frame para o domínio de `clk_ref`.


O bit START de `AES_CONTROL` é limpo automaticamente no ciclo seguinte de `clk_ref`, implementando o comportamento de pulso definido na seção 6.1.


### 3.4. Registradores de controle e status do sistema


Os campos de `SYSTEM_CONTROL` e `SYSTEM_STATUS`, definidos na seção 6.3 de [2], são utilizados na integração entre o front-end SPI e o PLL.


**Tabela 2 — Campos dos registradores SYSTEM_CONTROL e SYSTEM_STATUS.**


| Registrador | Endereço | Campo | Bits |
|---|---|---|---|
| `SYSTEM_CONTROL` | `0x0E` | `MEM_SEL_AES` | 0 |
| `SYSTEM_CONTROL` | `0x0E` | `PLL_ENABLE` | 1 |
| `SYSTEM_CONTROL` | `0x0E` | `PLL_DIV_SEL` | 3:2 |
| `SYSTEM_STATUS` | `0x0F` | `PLL_LOCKED` | 0 |


## 4. Implementação do PLL mock


O módulo [`minisoc_pll_mock.sv`](../../rtl/minisoc_pll/minisoc_pll_mock.sv) é um modelo RTL destinado à verificação funcional. Recebe o clock de referência de 2 GHz (`i_clk`), o reset global (`rst_n`), a habilitação (`i_enable`) e o seletor de divisor de dois bits (`i_div_sel`). Na saída, fornece o clock do sistema (`o_clk`) e o estado de lock (`o_locked`), conforme a seção 4.1 de [2].



O divisor de frequência foi implementado com um contador binário de três bits, `div_counter`, incrementado a cada borda de subida de `i_clk`. Cada bit do contador possui uma frequência dada por


$$
f_n = \frac{f_{\mathrm{ref}}}{2^{n+1}}, \qquad n \in \{0,1,2\}
$$


O seletor `i_div_sel` determina se o clock selecionado será a referência ou um dos três bits do contador.


**Tabela 3 — Frequências e períodos gerados pelo PLL mock.**


| `i_div_sel` | Divisor | Frequência | Período |
|---|---|---|---|
| `00` | /1 | 2 GHz | 500 ps |
| `01` | /2 | 1 GHz | 1 ns |
| `10` | /4 | 500 MHz | 2 ns |
| `11` | /8 | 250 MHz | 4 ns |


Os divisores atendem à seção 4.1 de [2], que estabelece as quatro frequências de saída. O clock de referência de 2 GHz atende ao requisito REQ-CLK-01.


Na primeira borda de subida de referência em que o PLL está habilitado e sem lock, o contador regressivo `lock_counter` recebe um valor pseudoaleatório entre 5 e 15. O contador é decrementado nos ciclos seguintes e o sinal interno `locked` é ativado quando o contador vale 1. Isso segue a espera pseudoaleatória estabelecida na seção 4.1 de [2].
Já a lógica de bloqueio e liberação do clock atende ao requisito REQ-PLL-01, que condiciona a liberação do clock do sistema à aquisição do lock.
 
## 5. Verificação funcional


O testbench autoverificável [`minisoc_top_tb.sv`](../../sim/minisoc_top_tb.sv) instancia [`minisoc_spi.sv`](../../rtl/minisoc_spi/minisoc_spi.sv) e [`minisoc_pll_mock.sv`](../../rtl/minisoc_pll/minisoc_pll_mock.sv) e verifica a comunicação SPI, o banco de registradores, a aquisição do lock e a frequência do PLL. Os módulos [`spi_master.sv`](../../sim/spi_master.sv) e [`clock_gen.sv`](../../sim/clock_gen.sv) são auxiliares da simulação e não fazem parte da especificação.


O mestre SPI opera com `clk_ext` de 250 MHz e SCLK de 25 MHz, enquanto `clk_ref`, de 2 GHz, possui fase inicial de 34° para exercitar a comunicação entre domínios.


O testbench usa quatro tarefas.


- `apply_reset()`: aplica o reset e verifica se o sinal de lock e o clock de saída estão em zero após a liberação do reset.
- `send_frame()`: envia um frame de 40 bits utilizando os sinais `start_r`, `busy_w` e `rx_valid_w`.
- `expect_reg()`: realiza a leitura em duas transações utilizando `send_frame()` e compara o payload recebido em `rx_frame_w[31:0]` com o valor esperado.
- `test_spi_with_pll()`: habilita o PLL pela escrita em `SYSTEM_CONTROL`, verifica a aquisição do lock, mede o período do clock e lê `SYSTEM_CONTROL` e `SYSTEM_STATUS` por SPI.




**Testes executados**




**1. Configuração do PLL por SPI nos quatro divisores**


O teste configura os divisores `/1`, `/2`, `/4` e `/8` por SPI e mede o período de `clk_sys` após a aquisição do lock.


![Configuração do PLL nos quatro divisores no Verdi](images/verdi_pll_quatro_divisores.png)


**Figura 4 — Configuração do PLL por SPI e formas de onda do clock nos quatro divisores.**


O marcador **M** e o cursor **C** delimitam aproximadamente **4,84 µs** entre o desligamento do PLL em `/2` e a habilitação em `/4`, perído do qual 
o testbench aplica o reset e envia os frames SPI para configurar o PLL.


**2. Escrita e leitura dos 12 registradores R/W restantes**


O teste escreve dados nos 12 registradores restantes e compara os valores lidos por SPI com os valores esperados. A Figura 5 mostra a escrita e a leitura de `KEY0` como exemplo.


![Escrita e leitura de KEY0 por SPI no Verdi](images/verdi_registradores_rw.png)


**Figura 5 — Escrita (a) e leitura (b) de `KEY0` por SPI.**


Em (a), a escrita no endereço `0x00` faz `cfg_key[127:96]` assumir `0x01234567`. Os cursores delimitam uma janela de **1,637 µs**. 
Em (b), o pedido de leitura é seguido por um NOP, e o mestre recebe o mesmo valor em `rx_frame_w[31:0]`. A janela de **3,268 µs** abrange as duas transações.


**3. Resultado geral da simulação**

A Figura 6 apresenta o resultado da execução completa do testbench no VCS.

![Resultado geral da simulação no terminal do VCS](images/testbench_terminal.png)

**Figura 6 — Resultado geral da verificação funcional no VCS.**

O testbench registrou `PASS` para os quatro divisores do PLL. As verificações do banco de registradores também passaram, incluindo a escrita e a leitura dos registradores R/W e a proteção contra escrita em `AES_STATUS`, `VERSION` e `SYSTEM_STATUS`.



## 6. Conclusão


Foram implementados o front-end SPI, o banco de registradores e o PLL mock. O testbench confirmou a escrita e a leitura dos 13 registradores R/W, a proteção dos três registradores somente leitura e o funcionamento do PLL, atendendo aos critérios de verificação da semana 05.


## Referências


1. **NIST.** *Advanced Encryption Standard (AES).* FIPS 197. Washington, D.C., 2001. Atualizado em 9 maio 2023. DOI: [10.6028/NIST.FIPS.197-upd1](https://doi.org/10.6028/NIST.FIPS.197-upd1). Acesso em: 7 out. 2026.


2. **MiniSoC AES.** *DV_BlockGuide_MiniSoCAES*, v1.0.0. Especificação do projeto.


3. **DHAKER, P.** *Introduction to SPI Interface.* Analog Dialogue, v. 52, n. 9, set. 2018. Disponível em: [Analog Devices](https://www.analog.com/en/resources/analog-dialogue/articles/introduction-to-spi-interface.html). Acesso em: 8 out. 2026.
V


