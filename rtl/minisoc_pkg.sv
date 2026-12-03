package minisoc_pkg;

		// Parâmetros do núcleo AES
    parameter logic [2:0] MODE_ECB = 3'd0;
    parameter logic [2:0] MODE_CBC = 3'd1;
    parameter logic [2:0] MODE_CTR = 3'd5;

    // Parâmetros para escravo SPI.
    parameter int SPI_FRAME_WIDTH = 40;

    parameter logic [1:0] SPI_MODE = 2'b00; // SPI Mode 0: CPOL = 0 e CPHA = 0

    parameter int VERSION = 32'b00000000_00000000_00000100_00000000; // v0.5.0 — semana 5, revisão 0
    // [31:16] versão principal
    // [15:8]  versão secundária
    // [7:0]   revisão

    // Interface nativa de memoria; reservada para as proximas semanas.
    parameter int MEM_ADDR_WIDTH = 10;
    parameter int MEM_DATA_WIDTH = 32;

    // Parâmetros do frame SPI
    parameter int PAYLOAD_WIDTH = 32;
    parameter int REG_ADDR_WIDTH = SPI_FRAME_WIDTH - PAYLOAD_WIDTH - 1 - 1; // tamanho de 6 bits

    typedef enum logic [3:0] {
        ST_IDLE          = 4'd0,
        ST_CHECK         = 4'd1,
        ST_KEY_EXPANSION = 4'd2,
        ST_READ_BLOCK    = 4'd3,
        ST_LOAD_STATE    = 4'd11,
        ST_ADD_ROUND_KEY = 4'd4,
        ST_SUB_BYTES     = 4'd5,
        ST_SHIFT_ROWS    = 4'd6,
        ST_MIX_COLUMNS   = 4'd7,
        ST_WRITE_BLOCK   = 4'd8,
        ST_CHECK_BLOCKS  = 4'd12,
        ST_DONE          = 4'd9,
        ST_ERROR         = 4'd10
    } state_t;
    

    parameter int unsigned RESET_RELEASE_CYCLES = 2;

endpackage
