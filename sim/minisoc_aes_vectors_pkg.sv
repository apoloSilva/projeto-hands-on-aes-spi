

package minisoc_aes_vectors_pkg;

    localparam logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f;
    localparam logic [127:0] IV = 128'h0f0e0d0c0b0a09080706050403020100;
    localparam logic [63:0] COUNTER = 64'h01234567ffffffff;
 

task automatic load_text(input string filename, output logic [31:0] num_blocks, output logic [127:0] TEXT [0:255]);
    int fd, byte_read;
    int unsigned num_bytes, padding;

    fd = $fopen(filename, "rb");
    if (fd == 0)
        $fatal(1, "Erro ao abrir %s", filename);

    TEXT = '{default: '0};
    num_bytes = 0;

    byte_read = $fgetc(fd);
    while (byte_read != -1) begin
        if (num_bytes >= 4095)
            $fatal(1, "O texto com preenchimento excede 256 blocos");

        TEXT[num_bytes / 16][127 - 8*(num_bytes % 16) -: 8] = byte_read[7:0]; // insere e avança o bloco a cada 16 bytes (128 bits)
        num_bytes++;
        byte_read = $fgetc(fd);
    end
    $fclose(fd);

    // Preenchimento PKCS#7
    padding = 16 - (num_bytes % 16); // calcula quantos de preenchimento serão adicionados, a partir do numero real de bytes ocupados
    for (int i = num_bytes % 16; i < 16; i++) // escre até o fim do bloco
        TEXT[num_bytes / 16][127 - 8*i -: 8] = padding[7:0];

    num_blocks = (num_bytes + padding) / 16;
endtask


endpackage