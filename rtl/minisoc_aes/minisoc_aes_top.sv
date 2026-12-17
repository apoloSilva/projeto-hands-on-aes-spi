module minisoc_aes_top
    import minisoc_pkg::*;
(
    input  logic                      o_locked,
    input  logic                      sys_clk,
    input  logic                      rst_n,

    // Configuração e estado
    input  logic [127:0]              cfg_key,
    input  logic [127:0]              cfg_iv,
    input  logic [63:0]               cfg_counter,
    input  logic [31:0]               num_blocks,
    input  logic [31:0]               aes_control,
    output logic [31:0]               aes_status,

    // Interface de memória
    output logic                      mem_we,
    output logic [MEM_ADDR_WIDTH-1:0] mem_addr,
    output logic [MEM_DATA_WIDTH-1:0] mem_wdata,
    input  logic [MEM_DATA_WIDTH-1:0] mem_rdata

);

    // Registradores e sinais internos


    state_t state_q;

    logic         start_exp;
    logic [3:0]   round_q;
    logic [1:0]   word_q;
    logic [8:0]   blocks_done_q;

    logic [127:0] key_q, round_key, result_block;
    logic [31:0]  num_blocks_q;
    logic [2:0]   mode_q;
    logic         decrypt_q, sel_mode;
    logic [127:0] memory_block_q; // guarda as palavras lidas da memória
    logic [127:0] cbc_chain_q, aes_block_in, mem_result_block;
    logic [127:0] iv_q;
    logic [63:0]  counter_q, counter_next_q;
    logic [7:0]   counter_byte_full_q, counter_carry_q;

    logic key_done, read_done, write_done;
    logic read_pending_q, start_sys, invalid_cfg;
    logic done_q, error_q, busy_q;

    // ========================================================
    // 1. Verificação da configuração e lógica de início
    // ========================================================

    assign invalid_cfg = (num_blocks_q == 32'd0)  ||
                         (num_blocks_q > 32'd256) ||
                         (mode_q > 3'd5)          ||
                         !o_locked;

    assign start_sys = aes_control[0]; // Pressupõe pulso no domínio de sys_clk

    // 0: CIPHER(); 1: INVCIPHER().
    assign sel_mode = decrypt_q && (mode_q <= 3'd2); // apenas os modos ECB, CBC e PCBC usam INVCIPHER()

    assign aes_block_in = (mode_q == MODE_ECB)               ? memory_block_q                 :
                          (mode_q == MODE_CBC &&  decrypt_q) ? memory_block_q                 :
                          (mode_q == MODE_CBC && !decrypt_q) ? (memory_block_q ^ cbc_chain_q) :
                          (mode_q == MODE_CTR)               ? (iv_q ^ {64'b0, counter_q})    :
                          '0;

    assign mem_result_block = (mode_q == MODE_ECB)               ? result_block                    :
                              (mode_q == MODE_CBC && decrypt_q)  ? (result_block ^ cbc_chain_q)    :
                              (mode_q == MODE_CBC && !decrypt_q) ? result_block                    :
                              (mode_q == MODE_CTR)               ? (result_block ^ memory_block_q) :
                              '0;

    // ========================================================
    // 2. Expansão de chave
    // ========================================================

    minisoc_aes_key_exp u_minisoc_aes_key_exp (
        .sys_clk   (sys_clk),
        .rst_n     (rst_n),
        .start_exp (start_exp),
        .key_start (key_q),
        .round_q   (round_q),
        .round_key (round_key), // chave da rodada round_q
        .key_done  (key_done)
    );

    // ========================================================
    // 3. Datapath AES
    // ========================================================

    minisoc_aes_dp u_minisoc_aes_dp (
        .clk          (sys_clk),
        .rst_n        (rst_n),
        .sel_mode     (sel_mode), // 0: CIPHER(); 1: INVCIPHER()
        .fsm_state    (state_q),
        .block        (aes_block_in),
        .round        (round_q),
        .round_key    (round_key),
        .result_block (result_block)
    );

    // ========================================================
    // 4. FSM e execução de rodadas
    // ========================================================

    always_ff @(posedge sys_clk or negedge rst_n) begin : AES_FSM
        if (!rst_n) begin
            state_q       <= ST_IDLE;
            round_q       <= 4'd0;
            key_q         <= '0;
            num_blocks_q  <= '0;
            mode_q        <= '0;
            decrypt_q     <= 1'b0;
            blocks_done_q <= '0;
            done_q        <= 1'b0;
            busy_q        <= 1'b0;
            error_q       <= 1'b0;
            start_exp     <= 1'b0;

            cbc_chain_q <= '0;
            iv_q        <= '0;
            counter_q   <= '0;
        end else begin
            unique case (state_q)

                ST_IDLE: begin
                    if (start_sys) begin
                        error_q       <= 1'b0;
                        blocks_done_q <= '0;
                        key_q         <= cfg_key;
                        num_blocks_q  <= num_blocks;
                        mode_q        <= aes_control[4:2];
                        decrypt_q     <= aes_control[1];
                        state_q       <= ST_CHECK;
                        busy_q        <= 1'b1;

                        cbc_chain_q <= cfg_iv;
                        iv_q        <= cfg_iv;
                        counter_q   <= cfg_counter;
                    end
                end

                ST_CHECK: begin
                    if (invalid_cfg) begin
                        error_q <= 1'b1;
                        state_q <= ST_ERROR;
                        busy_q  <= 1'b0;
                    end else begin
                        done_q    <= 1'b0; // zera o done de operação anterior   
                        state_q   <= ST_KEY_EXPANSION;
                        start_exp <= 1'b1;
                    end
                end

                ST_KEY_EXPANSION: begin
                    start_exp <= 1'b0;
                    if (key_done && !start_exp)
                        state_q <= ST_READ_BLOCK;
                    else
                        state_q <= ST_KEY_EXPANSION;
                end

                ST_READ_BLOCK: begin
                    if (read_done) begin
                        round_q <= sel_mode ? 4'd10 : 4'd0;
                        state_q <= ST_LOAD_STATE;
                    end else begin
                        state_q <= ST_READ_BLOCK;
                    end
                end

                ST_LOAD_STATE: begin
                    state_q <= ST_ADD_ROUND_KEY;
                end

                ST_ADD_ROUND_KEY: begin
                    if (sel_mode == 1'b0) begin
                        if (round_q == 4'd10) begin
                            state_q <= ST_WRITE_BLOCK;
                        end else begin
                            round_q <= round_q + 4'd1;
                            state_q <= ST_SUB_BYTES;
                        end
                    end else begin
                        if (round_q == 4'd10) begin
                            round_q <= round_q - 4'd1;
                            state_q <= ST_SHIFT_ROWS;
                        end else if (round_q > 4'd0) begin
                            state_q <= ST_MIX_COLUMNS;
                        end else begin
                            state_q <= ST_WRITE_BLOCK;
                        end
                    end
                end

                ST_SUB_BYTES: begin
                    if (sel_mode == 1'b0)
                        state_q <= ST_SHIFT_ROWS;
                    else
                        state_q <= ST_ADD_ROUND_KEY;
                end

                ST_SHIFT_ROWS: begin
                    if (sel_mode == 1'b1) begin
                        state_q <= ST_SUB_BYTES;
                    end else if (round_q == 4'd10) begin
                        state_q <= ST_ADD_ROUND_KEY;
                    end else begin
                        state_q <= ST_MIX_COLUMNS;
                    end
                end

                ST_MIX_COLUMNS: begin
                    if (sel_mode == 1'b0) begin
                        state_q <= ST_ADD_ROUND_KEY;
                    end else begin
                        round_q <= round_q - 4'd1;
                        state_q <= ST_SHIFT_ROWS;
                    end
                end

                ST_WRITE_BLOCK: begin
                    if (write_done) begin
                        blocks_done_q <= blocks_done_q + 9'd1;
                        state_q       <= ST_CHECK_BLOCKS;

                        if (mode_q == MODE_CBC) 
                            cbc_chain_q <= decrypt_q ? memory_block_q : result_block;
                        else if (mode_q == MODE_CTR)
                            counter_q <= counter_next_q;
                           
                    end else begin
                        state_q <= ST_WRITE_BLOCK;
                    end
                end

                ST_CHECK_BLOCKS: begin
                    if (32'(blocks_done_q) == num_blocks_q)
                        state_q <= ST_DONE;
                    else
                        state_q <= ST_READ_BLOCK;
                end

                ST_DONE: begin
                    done_q  <= 1'b1;
                    busy_q  <= 1'b0;
                    state_q <= ST_IDLE;
                end

                ST_ERROR: begin state_q <= ST_IDLE;
                    //done_q    <= 1'b0; // zera o done de operação anterior  
                end

                default: begin
                    state_q <= ST_IDLE;
                    busy_q  <= 1'b0;
                end
            endcase
        end
    end

    // ========================================================
    // 5. Interface e controle de leitura/escrita da memória
    // ========================================================

    // O número de blocos concluídos também é o índice do bloco atuals
    assign mem_addr   = {blocks_done_q[7:0], word_q};
    assign mem_we     = (state_q == ST_WRITE_BLOCK);
    assign mem_wdata  = mem_result_block[127 - 32*word_q -: 32];
    assign read_done  = (state_q == ST_READ_BLOCK) && read_pending_q && (word_q == 2'd3);
    assign write_done = mem_we && (word_q == 2'd3);

    // Lógica de acesso a memória pelo AES
    always_ff @(posedge sys_clk or negedge rst_n) begin : MEMORY_ACCESS
        if (!rst_n) begin
            word_q         <= '0;
            read_pending_q <= 1'b0;
            memory_block_q <= '0;
        end else begin
            case (state_q)
                ST_READ_BLOCK: begin
                    // Na primeira borda de subida de sys_clk, a RAM atualiza mem_rdata
                    // Na borda seguinte, o AES captura essa palavra em memory_block_q
                    read_pending_q <= ~read_pending_q;
                    if (read_pending_q) begin
                        memory_block_q[127 - 32*word_q -: 32] <= mem_rdata;
                        word_q <= word_q + 2'd1;
                    end
                end
                ST_WRITE_BLOCK: word_q <= word_q + 2'd1; // na escrita, apenas incremente o contador da palavra
                default: begin
                    word_q         <= '0;
                    read_pending_q <= 1'b0;
                end
            endcase
        end
    end

    // Calcula o próximo contador enquanto o bloco atual está em processamento.
    assign counter_carry_q[0] = 1'b1;
    for (genvar b = 0; b < 8; b++) begin : g_counter
        if (b > 0) begin : g_carry
            always_ff @(posedge sys_clk)
                counter_carry_q[b] <= &counter_byte_full_q[b-1:0];
        end

        always_ff @(posedge sys_clk) begin
            counter_byte_full_q[b] <= &counter_q[8*b +: 8];
            counter_next_q[8*b +: 8] <= counter_q[8*b +: 8] + 8'(counter_carry_q[b]);
        end
    end

    // ========================================================
    // 6. Saída de status
    // ========================================================

    assign aes_status = {
        20'b0, // reservado
        blocks_done_q,  // [11:3]
        error_q,        // [2]
        done_q,         // [1]
        busy_q          // [0]
    };

endmodule

