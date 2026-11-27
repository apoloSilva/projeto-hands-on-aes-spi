module minisoc_top_tb;
    import minisoc_pkg::*;

    localparam logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f;
    localparam logic [127:0] IV = 128'h0f0e0d0c0b0a09080706050403020100;
    localparam logic [63:0] COUNTER = 64'h01234567ffffffff;
    localparam logic [2:0] MODES [0:2] = '{3'b000, 3'b001, 3'b101};

    localparam logic [127:0] PLAIN [0:1] = '{
        128'h00112233445566778899aabbccddeeff,
        128'hffeeddccbbaa99887766554433221100
    };
    // Vetores de referência na mesma ordem de MODES.
    localparam logic [127:0] CIPHER [0:2][0:1] = '{
        '{128'h69c4e0d86a7b0430d8cdb78070b4c55a, 128'h1b872378795f4ffd772855fc87ca964d}, // ECB
        '{128'h16628846f7334843bc7321cc79661680, 128'h5176505d3a1a149f2f66b03f89890853}, // CBC
        '{128'hae9f208643309364462e8053a954597a, 128'h31fba6bcd7cc671428f6c343f2a8557d}  // CTR
    };

    logic clk_enable = 1'b0;
    logic rst_n = 1'b1;
    logic clk_ext, clk_ref;
    logic [SPI_FRAME_WIDTH-1:0] tx_frame_r = '0, rx_frame_w;
    logic start_r = 1'b0;
    logic busy_w, rx_valid_w;
    logic spi_sclk, spi_cs_n, spi_mosi, spi_miso;

    logic mem_clk = 1'b0;
    logic mem_i_wr_en = 1'b0;
    logic [MEM_ADDR_WIDTH-1:0] mem_i_addr = '0;
    logic [MEM_DATA_WIDTH-1:0] mem_i_data = '0, mem_o_data;
    bit saw_aes_busy;

    clock_gen #(.FREQ(250_000_000), .PHASE(0), .DUTY(50)) u_clk_ext (
        .enable(clk_enable), .clk(clk_ext)
    );
    clock_gen #(.FREQ(2_000_000_000), .PHASE(34), .DUTY(50)) u_clk_ref (
        .enable(clk_enable), .clk(clk_ref)
    );
    initial #1ns clk_enable = 1'b1;

    spi_master #(
        .SPI_MODE(0), .SPI_WIDTH_FRAME(SPI_FRAME_WIDTH), .DIV_FACTOR(10)
    ) u_spi_master (
        .rst_n, .clk(clk_ext),
        .tx_frame(tx_frame_r), .start(start_r), .busy(busy_w),
        .rx_valid(rx_valid_w), .rx_frame(rx_frame_w),
        .spi_sclk, .spi_cs_n, .spi_mosi, .spi_miso
    );

    minisoc_top u_minisoc_top (
        .clk(clk_ref), .rst_n,
        .spi_sclk, .spi_cs_n, .spi_mosi, .spi_miso,
        .mem_clk, .mem_i_wr_en, .mem_i_addr, .mem_i_data, .mem_o_data
    );

    // BUSY pode subir e cair entre duas leituras por SPI
    always @(posedge u_minisoc_top.aes_status[0])
        if (rst_n) saw_aes_busy = 1'b1;

    initial begin : sequencia_principal_de_testes
`ifdef FSDB
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, minisoc_top_tb);
`endif

        ////////////////////////////////////////
        // TESTE 1 - AES ENGINE E ESCRITA IN-PLACE
        ////////////////////////////////////////
        begin : teste_engine
            run_aes_case(0, 1'b0, 2);
            $display("PASS TESTE 1: AES engine, escrita in-place e status");
        end

        ////////////////////////////////////////
        // TESTE 2 - MODOS CBC E CTR
        ////////////////////////////////////////
        begin : teste_modos
            for (int mode_index = 1; mode_index < 3; mode_index++) begin
                run_aes_case(mode_index, 1'b0, 2);
                run_aes_case(mode_index, 1'b1, 2);
            end
            $display("PASS TESTE 2: cifragem e decifragem em CBC e CTR");
        end

        ////////////////////////////////////////
        // TESTE 3 - QUANTIDADE DE BLOCOS E CONFIGURAÇÕES INVÁLIDAS
        ////////////////////////////////////////
        begin : teste_blocos_e_configuracoes
            run_aes_case(0, 1'b1, 1);  
            run_aes_case(0, 1'b0, 256);

            // A última operação válida deixou DONE em 1
            write_reg(6'h0E, 32'h0000_000F); // devolve a posse da memória ao aes após run_aes_case
						
						//{num_blocks, mode}
						expect_invalid_cfg(32'd0,   3'b000); // ECB com 0 blocos, abaixo do mínimo de 1
						expect_invalid_cfg(32'd257, 3'b000); // ECB com 257 blocos, acima do máximo de 256
						expect_invalid_cfg(32'd1,   3'b110); // modo 110 reservado
						expect_invalid_cfg(32'd1,   3'b111); // modo 111 é reservado

            write_reg(6'h0E, 32'h0000_000E);
            $display("PASS TESTE 3: 1 e 256 blocos e rejeição de configurações inválidas");
 

        end

        $finish;
    end

    initial begin : timeout_global
        #1ms;
        $fatal(1, "Timeout nos testes da Semana 6");
    end

    task automatic run_aes_case(input int mode_index, input bit decrypt, input int num_blocks);
        logic [31:0] aes_control, status;
        logic [127:0] input_block, expected_block;

        @(negedge clk_ref);
        rst_n = 1'b0; // reinicia o sistema
        repeat (32) @(negedge clk_ref);
        rst_n = 1'b1;
        saw_aes_busy = 1'b0;
				
				// a interface externa tem o controle da memória após reset
        // carrega da memória externa a palavra mais significativa à menos significativa
        mem_i_wr_en = 1'b1;
        for (int block_index = 0; block_index < num_blocks; block_index++) begin
            input_block = decrypt ? CIPHER[mode_index][block_index % 2] : PLAIN[block_index % 2];
            for (int word_index = 0; word_index < 4; word_index++) begin
                mem_i_addr = MEM_ADDR_WIDTH'(4*block_index + word_index);
                mem_i_data = input_block[127 - 32*word_index -: 32];
                pulse_mem_clk();
            end
        end
        mem_i_wr_en = 1'b0; // desativa escrita
				
				// transfer KEY e IV via SPI
        for (int index = 0; index < 4; index++) begin
            write_reg(6'(index), KEY[127 - 32*index -: 32]);
            write_reg(6'(4 + index), IV[127 - 32*index -: 32]);
        end
        write_reg(6'h08, COUNTER[63:32]);
        write_reg(6'h09, COUNTER[31:0]);
        write_reg(6'h0A, 32'(num_blocks));
        aes_control = {27'b0, MODES[mode_index], decrypt, 1'b0};
        write_reg(6'h0B, aes_control);
        write_reg(6'h0E, 32'h0000_000E); // PLL habilitado em /8, memória externa
        do read_reg(6'h0F, status); while (status[0] !== 1'b1);
        wait (u_minisoc_top.rst_sys_n === 1'b1);
        write_reg(6'h0E, 32'h0000_000F); // transfere a memória para o AES
        write_reg(6'h0B, aes_control | 32'd1); // START

        do begin
            read_reg(6'h0C, status);
            if (status[2] !== 1'b0)
                $fatal(1, "AES respondeu com erro, status=%h", status);
        end while (status[1] !== 1'b1);

        if (!saw_aes_busy || status[0] !== 1'b0 || status[11:3] !== 9'(num_blocks))
            $fatal(1, "BUSY ou BLOCKS_DONE incorreto: modo=%b decrypt=%b blocos=%0d status=%h", MODES[mode_index], decrypt, num_blocks, status);

        // Devolve a memória ao mestre externo e lê os mesmos endereços
        write_reg(6'h0E, 32'h0000_000E);
        for (int block_index = 0; block_index < num_blocks; block_index++) begin
            expected_block = decrypt ? PLAIN[block_index % 2] : CIPHER[mode_index][block_index % 2];
            for (int word_index = 0; word_index < 4; word_index++) begin
                mem_i_addr = MEM_ADDR_WIDTH'(4*block_index + word_index);
                pulse_mem_clk();
                if (mem_o_data !== expected_block[127 - 32*word_index -: 32])
                    $fatal(1, "Resultado incorreto: modo=%b decrypt=%b bloco=%0d palavra=%0d esperado=%h recebido=%h", 
														MODES[mode_index], decrypt, block_index, word_index, expected_block[127 - 32*word_index -: 32], mem_o_data);
            end
        end

        $display("PASS: modo=%b decrypt=%b blocos=%0d", MODES[mode_index], decrypt, num_blocks);
    endtask

    task automatic expect_invalid_cfg(input logic [31:0] num_blocks, input logic [2:0] mode);
        logic [31:0] status;

        write_reg(6'h0A, num_blocks);
        write_reg(6'h0B, {27'b0, mode, 1'b0, 1'b1});
        read_reg(6'h0C, status);
        if (status[11:0] !== 12'h006)
            $fatal(1, "Configuração inválida: modo=%b blocos=%0d status esperado=0x006 recebido=%h", mode, num_blocks, status);
        $display("PASS: configuração rejeitada, modo=%b blocos=%0d status=%h", mode, num_blocks, status);
    endtask

    task automatic pulse_mem_clk();
        #5ns mem_clk = 1'b1;
        #5ns mem_clk = 1'b0;
    endtask

    task automatic write_reg(input logic [5:0] addr, input logic [31:0] data);
        send_frame({1'b0, addr, 1'b0, data});
    endtask

    task automatic read_reg(input logic [5:0] addr, output logic [31:0] data);
        send_frame({1'b1, addr, 1'b0, 32'b0});
        send_frame({1'b0, 6'h3F, 1'b0, 32'b0});
        data = rx_frame_w[31:0];
    endtask

    task automatic send_frame(input logic [SPI_FRAME_WIDTH-1:0] frame);
        @(negedge clk_ext);
        while (busy_w !== 1'b0) @(negedge clk_ext);
        tx_frame_r = frame;
        start_r = 1'b1;
        @(negedge clk_ext);
        start_r = 1'b0;
        do @(negedge clk_ext); while (rx_valid_w !== 1'b1);
    endtask
endmodule
