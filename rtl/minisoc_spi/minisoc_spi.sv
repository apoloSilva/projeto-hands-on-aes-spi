// O modulo SPI é baseado na lógica de escrava de uma interface SPI:
// os sinais de clock (spi_sclk) e chip select (spi_cs_n) são gerados pelo controlador externo
//
// Da especificação DV_BlockGuide_MiniSoCAES_v1.0.0:
//     SPI Mode 0: CPOL = 0 e CPHA = 0.
//     MOSI amostrado na borda de subida de spi_sclk.
//     MISO atualizado na borda de descida de spi_sclk.
//     Ordem de bits MSB-first.
//     spi_sclk máximo: 25 MHz.
//     Write: uma transação.
//     Read: duas transações; a primeira seleciona o endereço e a segunda desloca o valor lido.
//     O FRAME possui tamanho 40 bits tanto para o WRITE quanto para o pedido de READ.
//     No pedido de leitura, o payload de 32 bits é ignorado.
//
// A captura de rx_data pelo CDC deve terminar antes do próximo deslocamento no MOSI.
//
// SPI_MODE foi definido como 0 em minisoc_pkg

module minisoc_spi
    import minisoc_pkg::*;
(
    // Clock, reset e estado da PLL
    input  logic         clk_ref,
    input  logic         rst_n, // active low
    input  logic         o_locked,

    input  logic         spi_sclk,
    input  logic         spi_cs_n,
    input  logic         spi_mosi,
    output logic         spi_miso,

    // Registradores
    output logic [127:0] cfg_key,
    output logic [127:0] cfg_iv,
    output logic [63:0]  cfg_counter,
    output logic [31:0]  num_blocks, // número de blocos de 128 bits que o AES deve processar ao receber START
    output logic [31:0]  aes_control,
    input  logic [31:0]  aes_status,
    output logic [31:0]  system_control
);

    localparam int CPOL = SPI_MODE[1];
    localparam int CPHA = SPI_MODE[0];
    localparam int RX_SYNC_STAGES = 4;
    localparam int TX_SYNC_STAGES = 8;
		localparam int NUM_REGS_USED = 16; // KEY (4), IV (4), COUNTER (2), NUM_BLOCKS, AES_CONTROL, AES_STATUS, VERSION, SYSTEM_CONTROL e SYSTEM_STATUS
		localparam int NUM_READ_GROUPS = NUM_REGS_USED/4; // quatro registradores por grupo de leitura

		logic [31:0] read_group_q [0:NUM_READ_GROUPS-1];
		logic read_reply_q;

    logic [SPI_FRAME_WIDTH-1:0] rx_shift_q, rx_frame_ref_q, tx_data_ref_q;
    logic [$clog2(SPI_FRAME_WIDTH)+1:0] rx_bit_ctr, tx_bit_ctr;

    logic [REG_ADDR_WIDTH-1:0] reg_addr;
    logic [31:0] reg_bank [0:(1 << REG_ADDR_WIDTH)-1]; // mesmo de efetuar 2^6 - 1

    logic reg_rwb, tx_toggle_q, tx_load_valid_q;
    logic [NUM_REGS_USED-1:0] read_sel_q, write_sel_q;
    logic [31:0] bank_wdata_q;
    logic [PAYLOAD_WIDTH-1:0] reg_wdata, tx_data_spi_q;
    logic [TX_SYNC_STAGES-1:0] tx_sync_q;

    logic spi_sclk_w;
    logic rx_toggle_q, rx_frame_valid_q;
    logic [RX_SYNC_STAGES-1:0] rx_sync_q;

    assign spi_sclk_w = (CPOL ^ CPHA) ? ~spi_sclk : spi_sclk; // MOSI é amostrado na subida nos modos 0 (00) e 3 (11).

    // ========================================================
    // 1. MOSI_LOGIC
    // ========================================================

    // Amostra MOSI na borda inversa à utilizada pelo MISO.
    always_ff @(posedge spi_sclk_w or posedge spi_cs_n or negedge rst_n) begin : MOSI_LOGIC
        if (!rst_n) begin
            rx_bit_ctr <= '0;
            rx_shift_q <= '0;
            rx_toggle_q <= 1'b0;
        end else if (spi_cs_n) begin // IDLE
            rx_bit_ctr <= '0;
        end else begin
            // Desloca para rx_data e amostra spi_mosi.
            rx_shift_q <= (rx_shift_q << 1) | SPI_FRAME_WIDTH'(spi_mosi);

            rx_bit_ctr <= rx_bit_ctr + 1;

            if (rx_bit_ctr == SPI_FRAME_WIDTH-1) begin
                rx_bit_ctr <= '0;
                rx_toggle_q <= ~rx_toggle_q;
            end
        end
    end

    // ========================================================
    // 2. MOSI_CDC_LOGIC
    // ========================================================

    // Sincronizador de pulso por toggle.
    always_ff @(posedge clk_ref or negedge rst_n) begin : MOSI_CDC_LOGIC // talvez deva colocar negedge clk_ref
        if (!rst_n) begin
            rx_sync_q   <= '0;
            rx_frame_valid_q    <= 1'b0;
            rx_frame_ref_q <= '0;
        end else begin
            rx_sync_q <= (rx_sync_q << 1) | RX_SYNC_STAGES'(rx_toggle_q);

            rx_frame_valid_q <= rx_sync_q[RX_SYNC_STAGES-1] ^ rx_sync_q[RX_SYNC_STAGES-2]; // dura por apenas um ciclo de clk_ref

            if (rx_sync_q[RX_SYNC_STAGES-1] ^ rx_sync_q[RX_SYNC_STAGES-2])
                rx_frame_ref_q <= rx_shift_q;
        end
    end

    // ========================================================
    // 3. REGISTER_BANK_LOGIC - estratégia adotada na semana para fechar o timing no banco de registrador
    // ========================================================

    // Extrai cada campo do frame.
    assign reg_rwb = rx_frame_ref_q[SPI_FRAME_WIDTH-1];
    assign reg_addr = rx_frame_ref_q[SPI_FRAME_WIDTH-2:SPI_FRAME_WIDTH-REG_ADDR_WIDTH-1];
    assign reg_wdata = rx_frame_ref_q[SPI_FRAME_WIDTH-REG_ADDR_WIDTH-3:0]; // mesmo de [PAYLOAD_WIDTH-1:0]

    // Registra a decodificação antes de acessar o banco
    always_ff @(posedge clk_ref or negedge rst_n) begin : REGISTER_BANK_LOGIC
        if (!rst_n) begin
            foreach (reg_bank[i])
                reg_bank[i] <= '0;

            reg_bank[6'h0D] <= VERSION;
            tx_data_ref_q <= '0;
            tx_toggle_q <= 1'b0;
            read_sel_q <= '0; // selectiona o registrador para leitura
            write_sel_q <= '0; // sleciona o registrador para escrita
						read_reply_q <= 1'b0;
						
        end else begin
						// a função desse for é apenas gerar um sinal de habilitação individual para um dos NUM_REGS_USED a cada ciclo de clock
            for (int i = 0; i < NUM_REGS_USED; i++) begin
                read_sel_q[i] <= rx_frame_valid_q && reg_rwb && (reg_addr == REG_ADDR_WIDTH'(i)); // leitura
                write_sel_q[i] <= rx_frame_valid_q && !reg_rwb && (reg_addr == REG_ADDR_WIDTH'(i)); // escrita
            end
						
						// registradores do núcleo AES são atualizados a cada ciclo de clock
            reg_bank[6'h0C] <= aes_status;
            reg_bank[6'h0F] <= {31'b0, o_locked};
            reg_bank[6'h0B][0] <= 1'b0;
						
						// na mesma que borda que os bits em bank_wdata_q são atualizados (bank_wdata_q <= reg_wdata) no próximo always_ff, 
						// ocorre a habilitação de escrita (write_sel_q)
						// logo, a escrita em reg_bank[i] ocorre apenas no próximo ciclo de clock
            for (int i = 0; i < 12; i++)
                if (write_sel_q[i])
                    reg_bank[i] <= bank_wdata_q;

            if (write_sel_q[14])
                reg_bank[6'h0E] <= bank_wdata_q;
 
						// read_reply_q transfere o valor do registrador para tx_data_ref_q inverte tx_toggle_q 
						// apenas se algum registrador estiver selecionado para leitura
						// ler o registrador de acordo com o valor em read_sel_q
						read_reply_q <= |read_sel_q;
            if (read_reply_q) begin
								// estratégia para diminuir a  lógica combinacional entre os registradores
								// dvidindo a leitura em 4 blocos de forma a reduzir a progração de seleçaõ entre os registradores
								tx_data_ref_q <= {8'b0, read_group_q[0] | read_group_q[1] | read_group_q[2] | read_group_q[3]};

                tx_toggle_q <= ~tx_toggle_q;
            end
        end
    end

    always_ff @(posedge clk_ref) begin
        bank_wdata_q <= reg_wdata;
				
				// o for abaixo descrever quatro multiplexadores
				for (int g = 0; g < NUM_READ_GROUPS; g++) begin // selecionado primero o grupo
						// cada iteração descreve a lógica de um grupo
						// cada grupo e registrado é selecionado em paraelo, diiminuir a lógica combinacional entre os registrades
						read_group_q[g] <= ({32{read_sel_q[4*g]}}   & reg_bank[4*g])   |
															 ({32{read_sel_q[4*g+1]}} & reg_bank[4*g+1]) |
															 ({32{read_sel_q[4*g+2]}} & reg_bank[4*g+2]) |
															 ({32{read_sel_q[4*g+3]}} & reg_bank[4*g+3]);
				end
    end

    // Atribui os valores dos registradores aos sinais externos.
    assign cfg_key = {reg_bank[6'h00], reg_bank[6'h01], reg_bank[6'h02], reg_bank[6'h03]};
    assign cfg_iv = {reg_bank[6'h04], reg_bank[6'h05], reg_bank[6'h06], reg_bank[6'h07]};
    assign cfg_counter = {reg_bank[6'h08], reg_bank[6'h09]};

    assign num_blocks     = reg_bank[6'h0A];
    assign aes_control    = reg_bank[6'h0B];
    assign system_control = reg_bank[6'h0E];

    // ========================================================
    // 4. MISO_CDC_LOGIC
    // ========================================================

    // Sincronizador de pulso por toggle.
    always_ff @(posedge spi_sclk_w or posedge spi_cs_n or negedge rst_n) begin : MISO_CDC_LOGIC
        if (!rst_n) begin
            tx_sync_q   <= '0;
            tx_load_valid_q <=  1'b0;
            tx_data_spi_q   <= '0;
        end else if (spi_cs_n) begin
            tx_load_valid_q <= 1'b0;  // zera apenas entre transações
        end else begin
                tx_sync_q <= (tx_sync_q << 1) | TX_SYNC_STAGES'(tx_toggle_q);

                if (tx_sync_q[TX_SYNC_STAGES-1] ^ tx_sync_q[TX_SYNC_STAGES-2]) begin
                    tx_data_spi_q <= tx_data_ref_q[PAYLOAD_WIDTH-1:0];
                    tx_load_valid_q <= 1'b1; // mantém spi_miso em zero por TX_SYNC_STAGES (8) bordas de subida de spi_sclk_w, de forma a alinhar como o payload
                end
        end
    end

    // ========================================================
    // 5. MISO_LOGIC
    // ========================================================

    // Serializa o payload em MISO, MSB-first.
    always_ff @(negedge spi_sclk_w or posedge spi_cs_n or negedge rst_n) begin : MISO_LOGIC
        if (!rst_n) begin
            tx_bit_ctr <= '0;
            spi_miso   <= 1'b0;
        end else if (spi_cs_n) begin
            tx_bit_ctr <= '0;
            spi_miso   <= 1'b0;
        end else if (tx_load_valid_q && (tx_bit_ctr < PAYLOAD_WIDTH)) begin
            spi_miso <= tx_data_spi_q[PAYLOAD_WIDTH - 1 - tx_bit_ctr];
            tx_bit_ctr <= tx_bit_ctr + 1'b1;
        end else begin
            spi_miso <= 1'b0;
        end
    end
 
endmodule
