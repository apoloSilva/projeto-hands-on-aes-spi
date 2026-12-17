module minisoc_top_tb;
  
    import minisoc_pkg::*;

    localparam logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f;
    localparam logic [127:0] IV = 128'h0f0e0d0c0b0a09080706050403020100;
    localparam logic [63:0] COUNTER = 64'h01234567ffffffff;
 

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

    `include "minisoc_top_tb_tasks.svh"

////////////////////////////////////////
// MÓDULOS AUXILIARES DE VERIFICAÇÃO
////////////////////////////////////////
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

    initial begin : sequencia_de_testes
        logic [1:0]   div_sel;
        logic [31:0]  sys_status;
        logic [127:0] PLAIN_TEXT_ORG [0:255];
        int           num_blocks;

`ifdef FSDB
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, minisoc_top_tb);
`endif

        ////////////////////////////////////////
        // RESET
        ////////////////////////////////////////
        #2ns rst_n = 1'b0;
        repeat (4) @(negedge clk_ext);
        rst_n = 1'b1;

        ////////////////////////////////////////
        // CONFIGURA E HABILITA O PLL
        ////////////////////////////////////////
        div_sel = 2'b00; // Divisão por 1
        // O bit [1] habilita o PLL e o bit [0] mantém MEM_SEL_AES em zero.
        write_reg(6'h0E, {28'b0, div_sel, 1'b1, 1'b0});

        do begin
            read_reg(6'h0F, sys_status);
        end while (sys_status[0] !== 1'b1);

         // CARREGA O PLAIN TEXT ORIGINAL
        load_text("../../sim/plain_text_org.txt", num_blocks, PLAIN_TEXT_ORG); // fornece a quantidade de blocos em PLAIN_TEXT_ORG
	 		  $display("plain_text_org.txt | %0d blocos AES de 128 bits | %0d bytes apos o preenchimento", num_blocks, 16*num_blocks);

        ////////////////////////////////////////
        // TESTE 1 - MODO ECB
        ////////////////////////////////////////
        begin : test_ecb
            logic [127:0] CIPHER_TEXT_ECB [0:255], PLAIN_TEXT_ECB [0:255];

            run_aes_case(MODE_ECB, 1'b0, KEY, '0, '0, num_blocks, "../../sim/plain_text_org.txt");
            read_mem(num_blocks, CIPHER_TEXT_ECB, "cipher_text_ecb.txt"); // ler da memória e criar o arquivo cipher_text_ecb.txt

            run_aes_case(MODE_ECB, 1'b1, KEY, '0, '0, num_blocks, "cipher_text_ecb.txt");
            read_mem(num_blocks, PLAIN_TEXT_ECB, "plain_text_ecb.txt"); // ler da memória e criar o arquivo plain_text_ecb.txt

            // Compara PLAIN_TEXT_ECB com PLAIN_TEXT_ORG.
            for (int i = 0; i < num_blocks; i++) begin
                if (PLAIN_TEXT_ECB[i] !== PLAIN_TEXT_ORG[i])
                    $fatal(1, "ECB decifragem: bloco %0d, esperado=%032h, lido=%032h", i, PLAIN_TEXT_ORG[i], PLAIN_TEXT_ECB[i]);
            end

            $display("PASS TESTE 1: cifragem e decifragem em ECB");
        end

        ////////////////////////////////////////
        // TESTE 2 - MODO CBC
        ////////////////////////////////////////
				begin: test_cbc
					logic [127:0] CIPHER_TEXT_CBC [0:255], PLAIN_TEXT_CBC [0:255];
					
					run_aes_case(MODE_CBC, 1'b0, KEY, IV, COUNTER, num_blocks, "../../sim/plain_text_org.txt");
					read_mem(num_blocks, CIPHER_TEXT_CBC, "cipher_text_cbc.txt"); // ler da memória e criar o arquivo cipher_text_cbc.txt

          run_aes_case(MODE_CBC, 1'b1, KEY, IV, COUNTER, num_blocks, "cipher_text_cbc.txt");
          read_mem(num_blocks, PLAIN_TEXT_CBC, "plain_text_cbc.txt"); // ler da memória e criar o arquivo plain_text_cbc.txt

          // Compara PLAIN_TEXT_CBC com PLAIN_TEXT_ORG.
          for (int i = 0; i < num_blocks; i++) begin
              if (PLAIN_TEXT_CBC[i] !== PLAIN_TEXT_ORG[i])
                  $fatal(1, "CBC decifragem: bloco %0d, esperado=%032h, lido=%032h", i, PLAIN_TEXT_ORG[i], PLAIN_TEXT_CBC[i]);
          end

          $display("PASS TESTE 2: cifragem e decifragem em CBC");
				end

        ////////////////////////////////////////
        // TESTE 3 - MODO CTR
        ////////////////////////////////////////
				begin: test_ctr
					logic [127:0] CIPHER_TEXT_CTR [0:255], PLAIN_TEXT_CTR [0:255];
					
					run_aes_case(MODE_CTR, 1'b0, KEY, IV, COUNTER, num_blocks, "../../sim/plain_text_org.txt");
					read_mem(num_blocks, CIPHER_TEXT_CTR, "cipher_text_ctr.txt"); // ler da memória e criar o arquivo cipher_text_ctr.txt

          run_aes_case(MODE_CTR, 1'b1, KEY, IV, COUNTER, num_blocks, "cipher_text_ctr.txt");
          read_mem(num_blocks, PLAIN_TEXT_CTR, "plain_text_ctr.txt"); // ler da memória e criar o arquivo plain_text_ctr.txt

          // Compara PLAIN_TEXT_CTR com PLAIN_TEXT_ORG.
          for (int i = 0; i < num_blocks; i++) begin
              if (PLAIN_TEXT_CTR[i] !== PLAIN_TEXT_ORG[i])
                  $fatal(1, "CTR decifragem: bloco %0d, esperado=%032h, lido=%032h", i, PLAIN_TEXT_ORG[i], PLAIN_TEXT_CTR[i]);
          end

          $display("PASS TESTE 3: cifragem e decifragem em CTR");
				end


        $finish;
    end

    initial begin : timeout_global
        #1ms;
        $fatal(1, "Timeout nos testes da Semana 6");
    end
endmodule
