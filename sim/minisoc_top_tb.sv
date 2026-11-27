module minisoc_top_tb;


    import minisoc_pkg::*;


    logic clk_enable = 1'b0;
    logic rst_n = 1'b1;
    logic clk_ext, clk_ref, clk_sys, o_locked;


    logic [SPI_FRAME_WIDTH-1:0] tx_frame_r = '0, rx_frame_w;
    logic start_r = 1'b0;
    logic busy_w, rx_valid_w;
    logic spi_sclk, spi_cs_n, spi_mosi, spi_miso;


    logic [127:0] cfg_key, cfg_iv;
    logic [63:0] cfg_counter;
    logic [31:0] num_blocks, aes_control, system_control;
    logic [31:0] aes_status = 32'h0000_040A; // status qualquer
    logic check_ro = 1'b0;


    // Geradores de clock.
    clock_gen #(.FREQ(250_000_000), .PHASE(0), .DUTY(50)) u_clk_ext (
        .enable(clk_enable), .clk(clk_ext)
    );


    clock_gen #(.FREQ(2_000_000_000), .PHASE(34), .DUTY(50)) u_clk_ref (
        .enable(clk_enable), .clk(clk_ref)
    );


    // No Verdi, observe clk_enable subir em 1000 ps e os clocks iniciarem.
    initial #1ns clk_enable = 1'b1;


    // Mestre SPI em Mode 0, com SCLK de 25 MHz.
    spi_master #(
        .SPI_MODE(0), .SPI_WIDTH_FRAME(SPI_FRAME_WIDTH), .DIV_FACTOR(10)
    ) u_spi_master (
        .rst_n, .clk(clk_ext),
        .tx_frame(tx_frame_r), .start(start_r), .busy(busy_w),
        .rx_valid(rx_valid_w), .rx_frame(rx_frame_w),
        .spi_sclk, .spi_cs_n, .spi_mosi, .spi_miso
    );


////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// MODULOS EM TESTE //////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////


    minisoc_spi u_minisoc_spi (
        .clk_ref, .rst_n, .o_locked, // Portas e sinais de mesmo nome.
        .spi_sclk, .spi_cs_n, .spi_mosi, .spi_miso,
        .cfg_key, .cfg_iv, .cfg_counter, .num_blocks,
        .aes_control, .aes_status, .system_control
    );


    minisoc_pll_mock u_minisoc_pll_mock (
        .rst_n, .clk(clk_ref),
        .pll_enable(system_control[1]), .pll_div_sel(system_control[3:2]),
        .sys_clk(clk_sys), .o_locked
    );


////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// EXECUÇÃO DE TESTES ////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////


    // A cada borda de subida de clk_sys, exige que o_locked esteja em 1.
    always @(posedge clk_sys) begin
        if (o_locked !== 1'b1)
            $fatal(1, "clk_sys subiu antes do lock");
    end


    initial begin : sequencia_principal_de_testes
`ifdef FSDB
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, minisoc_top_tb);
`endif


        // PLL via SPI (0 a 32395000 ps). Cada divisor começa com um reset.
        // No Verdi, observe rst_n, i_div_sel, i_enable, o_clk e o_locked.
        for (int sel = 0; sel < 4; sel++) begin
            apply_reset();
            test_pll_spi(2'(sel));
        end


        // Banco de registradores com o PLL em /8 (32395000 a 98651000 ps).
        begin : test_registers


            logic [31:0] data [0:11];


            // 12 palavras para testar KEY0 a KEY3 (0 a 3), IV0 a IV3 (4 a 7), COUNTER_HI e COUNTER_LO (8 a 9),
            // NUM_BLOCKS (10) e AES_CONTROL (11).
            data = '{
                    32'h01234567, 32'h89ABCDEF, 32'h10203040, 32'h50607080, 32'h90A0B0C0,
                    32'hD0E0F001, 32'h76543210, 32'hFEDCBA98, 32'h13579BDF, 32'h2468ACE0,
                    32'd2, 32'h00000006
            };


            // Escrita dos 12 registradores R/W de 0x00 a 0x0B (32395000 a 51787000 ps).
            // No Verdi, observe spi_mosi, rx_shift_q, rx_toggle_q, rx_sync_q, rx_frame_valid_q e cfg_key.
            for (int i = 0; i < 12; i++)
                send_frame({1'b0, 6'(i), 1'b0, data[i]});


            // Verifica as saídas do banco após as escritas.
            if (cfg_key     !== {data[0], data[1], data[2], data[3]} || // KEY0 a KEY3
                cfg_iv      !== {data[4], data[5], data[6], data[7]} || // IV0 a IV3
                cfg_counter !== {data[8], data[9]}                   || // COUNTER_HI e COUNTER_LO
                num_blocks  !== data[10]                             || // NUM_BLOCKS
                aes_control !== data[11])                               // AES_CONTROL
                $fatal(1, "Saidas do banco de registradores incorretas");


            // Leitura por SPI dos mesmos registradores (51787000 a 90571000 ps).
            // No Verdi, observe rx_frame_w, tx_toggle_q, tx_sync_q, tx_load_valid_q e tx_data_spi_q.
            for (int i = 0; i < 12; i++)
                expect_reg(6'(i), data[i]);


            // Lê SYSTEM_CONTROL com o divisor /8 e PLL habilitado (90571000 a 93803000 ps).
            expect_reg(6'h0E, 32'h0000_000E);


            // Proteção contra escrita (93803000 a 98651000 ps). No Verdi, observe check_ro e reg_bank.
            // Ativa o monitor e tenta gravar valores diferentes dos atuais.
            check_ro = 1'b1;


            send_frame({1'b0, 6'h0C, 1'b0, ~aes_status}); // AES_STATUS
            send_frame({1'b0, 6'h0D, 1'b0, ~VERSION}); // VERSION
            send_frame({1'b0, 6'h0F, 1'b0, 32'd0}); // SYSTEM_STATUS


            check_ro = 1'b0;


            $display("PASS banco de registradores e protecao contra escrita read only");


        end


        $finish;
    end


////////////////////////////////////////////////////////////////////////////////////


    initial begin : timeout_global
        #200us;
        $fatal(1, "Timeout no teste SPI + PLL");
    end


////////////////////////////////////////////////////////////////////////////////////


    // Com check_ro em 1, compara o conteúdo do banco com os valores esperados em cada descida de clk_ref.
    // A descida ocorre depois da escrita e antes da próxima atualização de status, permitindo verificar por violações sobre os registradores read only
    // Nessa fase, o PLL permanece em lock, então o valor esperado de SYSTEM_STATUS é 32'd1
    always @(negedge clk_ref) begin
        if (check_ro &&
            (u_minisoc_spi.reg_bank[6'h0C] !== aes_status ||
             u_minisoc_spi.reg_bank[6'h0D] !== VERSION ||
             u_minisoc_spi.reg_bank[6'h0F] !== 32'd1))
            $fatal(1, "Registrador somente leitura alterado");
    end


    /////////////////////////////////////////////////////////////////
    // DEFININDO TAREFAS
    /////////////////////////////////////////////////////////////////


    // Aplica o reset e aguarda quatro bordas de descida de clk_ref.
    // Libera o reset na borda de descida seguinte de clk_ref.
    task automatic apply_reset();
        @(negedge clk_ref);
        rst_n = 1'b0;
        repeat (4) @(negedge clk_ref);
        rst_n = 1'b1;


        // Na próxima borda de descida de clk_ref, verifica se o PLL está sem lock
        // e se a saída de clock está em nível baixo.
        @(negedge clk_ref);
        if ({o_locked, clk_sys} !== 2'b00)
            $fatal(1, "PLL deveria estar desligado apos reset");
    endtask


    // Aguarda o mestre ficar livre, pulsa start_r por um ciclo de clk_ext
    // e espera rx_valid_w sinalizar a conclusão da transação.
    task automatic send_frame(input logic [SPI_FRAME_WIDTH-1:0] frame);
        @(negedge clk_ext);
        while (busy_w !== 1'b0) @(negedge clk_ext);
        tx_frame_r = frame;
        start_r = 1'b1;
        @(negedge clk_ext);
        start_r = 1'b0;


        do @(negedge clk_ext); while (rx_valid_w !== 1'b1); // loop até rx_valid_w = 1 
    endtask


    // Envia o pedido de leitura e depois um NOP em MOSI para receber o dado.
    // Compara os 32 bits menos significativos recebidos com o valor esperado.
    task automatic expect_reg(input logic [5:0] addr, input logic [31:0] expected);
        send_frame({1'b1, addr, 1'b0, 32'b0});
        send_frame({1'b0, 6'h3F, 1'b0, 32'b0}); // NOP em MOSI.


        if (rx_frame_w[31:0] !== expected)
            $fatal(1, "SPI addr=%h esperado=%h recebido=%h", addr, expected, rx_frame_w[31:0]);
    endtask


    // Recebe o seletor do divisor. 00, 01, 10 e 11 selecionam /1, /2, /4 e /8.
    task automatic test_pll_spi(input logic [1:0] div_sel);
        realtime t0, periodo, esperado;


        // Antes da habilitação, SYSTEM_STATUS deve valer 32'd0 (PLL desativado)
        // expect_reg encerra a simulação se a leitura diferir desse valor.
        expect_reg(6'h0F, 32'd0);


        // Em SYSTEM_CONTROL, os bits [3:2] selecionam o divisor.
        // O bit [1] habilita o PLL e o bit [0] mantém MEM_SEL_AES em zero.
        send_frame({1'b0, 6'h0E, 1'b0, {28'b0, div_sel, 1'b1, 1'b0}}); //


        // Confere a escrita pela saída do banco de registradores.
        if (system_control !== {28'b0, div_sel, 1'b1, 1'b0})
            $fatal(1, "Escrita SPI em SYSTEM_CONTROL incorreta");


        // Após confirmar o lock, aguarda duas bordas de subida de clk_sys.
        // Mede um período entre a segunda borda de subida e a seguinte.
        wait (o_locked === 1'b1);
        repeat (2) @(posedge clk_sys);
        t0 = $realtime;
        @(posedge clk_sys);
        periodo = $realtime - t0;


        // clk_ref de 2 GHz tem período de 0,5 ns.
        // O período esperado é o período de clk_ref vezes o divisor, com tolerância de ±1 ps.
        esperado = 0.5 * (1 << div_sel);
        if (periodo < esperado - 0.001 || periodo > esperado + 0.001)
            $fatal(1, "PLL /%0d: periodo de %0.3f ns, esperado %0.3f ns", 1 << div_sel, periodo, esperado);


        // Após o lock, SYSTEM_STATUS deve valer 32'd1, com PLL_LOCKED no bit 0.
        expect_reg(6'h0F, 32'd1);


        $display("PASS SPI + PLL /%0d: periodo de %0.3f ns", 1 << div_sel, periodo);
    endtask


endmodule





