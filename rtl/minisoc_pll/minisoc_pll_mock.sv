module minisoc_pll_mock (
    input  logic       rst_n,
    input  logic       clk_in,      // Referência de 2 GHz (REQ-CLK-01).
    input  logic       pll_enable,
    input  logic [1:0] pll_div_sel,  // 00: /1, 01: /2, 10: /4, 11: /8.
    output logic       clk_out,
    output logic       o_locked
);

    logic [2:0] div_counter;
    logic clk_selected, locked;

    int unsigned lock_counter;

    // ========================================================
    // 1. LÓGICA DO DIVISOR DE FREQUÊNCIA
    // REQ-CLK-01: divisores disponíveis: /1, /2, /4 e /8
    // ========================================================

    // Divisor de frequência
    always_ff @(posedge clk_in or negedge rst_n) begin
        if (!rst_n)
            div_counter <= '0;
        else
            div_counter <= div_counter + 1'b1; // Cada bit divide freq(clk) por 2^(n+1).
    end

    // Seleção do clock
    always_comb begin 
        case (pll_div_sel)
            2'b00: clk_selected = clk_in;          // 2 GHz
            2'b01: clk_selected = div_counter[0]; // 1 GHz
            2'b10: clk_selected = div_counter[1]; // 500 MHz
            2'b11: clk_selected = div_counter[2]; // 250 MHz
            default: clk_selected = 1'b0;
        endcase
    end

    // ====================================================================================
    // 2. AQUISIÇÃO DO LOCK DO PLL
    // Especificação, seção 4.1, página 5: Após a ativação do enable, o modelo aguarda uma
    // quantidade pseudoaleatória de ciclos do clock de referência e então eleva o_locked.
    // ====================================================================================

    always_ff @(posedge clk_in or negedge rst_n) begin
        if (!rst_n) begin
            locked       <= 1'b0;
            lock_counter <= 0;
        end
        else if (!pll_enable) begin
            locked       <= 1'b0;
            lock_counter <= 0;
        end
        else if (!locked) begin
            if (lock_counter == 0) begin
                lock_counter <= $urandom_range(15, 5); // intervalo adotado: 5 a 15 ciclos
            end
            else if (lock_counter == 1) begin
                locked       <= 1'b1; // indica a aquisição do lock
                lock_counter <= 0;
            end
            else begin
                lock_counter <= lock_counter - 1; // cecrementa a cada ciclo de clock
            end
        end
    end

    // ===================================================================================================
    // 3. STATUS DO LOCK E LIBERAÇÃO DO CLOCK
    // Especificação, seção 4.1, página 5: Quando desabilitado, o sinal locked permanece em 0 e o clock de sistema é mantido bloqueado.
    // ===================================================================================================

    assign o_locked = rst_n && pll_enable && locked;
    assign clk_out = clk_selected & o_locked; // REQ-PLL-01: seção 11, página 14. O clock do sistema só é liberado após PLL_LOCKED.

endmodule
