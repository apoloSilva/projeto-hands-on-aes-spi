task automatic run_aes_case(input logic [2:0] mode, input bit decrypt,
                            input logic [127:0] cfg_key, input logic [127:0] cfg_iv,
                            input logic [63:0] cfg_counter, input logic [31:0] num_blocks,
                            input string filename = "");
    // Variáveis locais
    logic [31:0] sys_status, aes_status, sys_control;

    // O PLL já deve estar configurado e habilitado.
    read_reg(6'h0F, sys_status);
    if (sys_status[0] !== 1'b1)
        $fatal(1, "PLL sem lock, SYSTEM_STATUS=%h", sys_status);

    // Ler AES_STATUS até que BUSY seja 0.
    do begin
        read_reg(6'h0C, aes_status);
    end while (aes_status[0] !== 1'b0);

    // Se o AES tiver a posse da memória, devolvê-la ao mestre externo.
    read_reg(6'h0E, sys_control);
    if (sys_control[0] == 1'b1)
        write_reg(6'h0E, {sys_control[31:1], 1'b0});

    // Carregar os blocos de texto claro ou cifrado na memória.
    write_mem(num_blocks, filename);

    // Escrever nos registradores de configuração via SPI, de acordo com o modo.
    for (int i = 0; i < 4; i++)
        write_reg(6'(i), cfg_key[127 - 32*i -: 32]);

    case (mode)
        MODE_CBC, MODE_CTR: begin // CBC e CTR usam IV
            for (int i = 0; i < 4; i++)
                write_reg(6'(4 + i), cfg_iv[127 - 32*i -: 32]);

            if (mode == MODE_CTR) begin // Apenas CTR usa o contador
                write_reg(6'h08, cfg_counter[63:32]);
                write_reg(6'h09, cfg_counter[31:0]);
            end
        end
        default: begin end
    endcase

    write_reg(6'h0A, num_blocks);

    // Transferir a posse da memória ao AES e escrever em AES_CONTROL (START, DECRYPT e MODE).
    write_reg(6'h0E, {sys_control[31:1], 1'b1});
    write_reg(6'h0B, {27'b0, mode, decrypt, 1'b1});

    // Aguardar o fim da operação e verifica ERROR.
    do begin
        read_reg(6'h0C, aes_status);
        if (aes_status[2] !== 1'b0)
            $fatal(1, "Erro na operação AES, AES_STATUS=%h", aes_status);
    end while (aes_status[1:0] !== 2'b10); // DONE = 1 e BUSY = 0

    write_reg(6'h0E, {sys_control[31:1], 1'b0}); // devolve a posse da memória ao controlador externo
endtask


task automatic write_mem(input logic [31:0] num_blocks, input string filename = "");
    logic [127:0] TEXT [0:255];
    logic [31:0] file_blocks;

    if ((num_blocks >= 32'd1 && num_blocks <= 32'd256) !== 1'b1)
        $fatal(1, "NUM_BLOCKS inválido para write_mem, NUM_BLOCKS=%0d", num_blocks);

    if (filename == "")
        $fatal(1, "Informe o arquivo de entrada para write_mem");

    load_text(filename, file_blocks, TEXT);

    if (num_blocks > file_blocks)
        $fatal(1, "Solicitados %0d blocos, mas %s fornece %0d", num_blocks, filename, file_blocks);

    // Escrever na memória compartilhada da palavra mais significativa à menos significativa.
    mem_i_wr_en = 1'b1;
    for (int block_index = 0; block_index < num_blocks; block_index++) begin
        for (int word_index = 0; word_index < 4; word_index++) begin
            mem_i_addr = MEM_ADDR_WIDTH'(4*block_index + word_index);
            mem_i_data = TEXT[block_index][127 - 32*word_index -: 32];
            pulse_mem_clk();
        end
    end
    mem_i_wr_en = 1'b0; // Desativa a escrita
endtask


task automatic read_mem(input logic [31:0] num_blocks, output logic [127:0] TEXT [0:255], input string filename = "");
    int fd;

    if ((num_blocks >= 32'd1 && num_blocks <= 32'd256) !== 1'b1)
        $fatal(1, "NUM_BLOCKS inválido para read_mem, NUM_BLOCKS=%0d", num_blocks);

    fd = 0;
    if (filename != "") begin
        fd = $fopen(filename, "w");
        if (fd == 0)
            $fatal(1, "Erro ao abrir %s para escrita", filename);
    end

    mem_i_wr_en = 1'b0; // mantém a memória no modo de leitura
    for (int block_index = 0; block_index < num_blocks; block_index++) begin
        for (int word_index = 0; word_index < 4; word_index++) begin
            mem_i_addr = MEM_ADDR_WIDTH'(4*block_index + word_index);
            pulse_mem_clk();
            TEXT[block_index][127 - 32*word_index -: 32] = mem_o_data;
        end

        if (fd != 0) begin // cada bloco gera 16 bytes, na mesma ordem em que load_text os lê com $fgetc
            for (int byte_index = 0; byte_index < 16; byte_index++)
                $fwrite(fd, "%c", TEXT[block_index][127 - 8*byte_index -: 8]);
        end
    end

    if (fd != 0)
        $fclose(fd);
endtask


task automatic read_reg(input logic [5:0] addr, output logic [31:0] data);
    send_frame({1'b1, addr, 1'b0, 32'b0});
    send_frame({1'b0, 6'h3F, 1'b0, 32'b0}); // Endereço de NOP
    data = rx_frame_w[31:0];
endtask

task automatic write_reg(input logic [5:0] addr, input logic [31:0] data);
    send_frame({1'b0, addr, 1'b0, data});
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

task automatic pulse_mem_clk();
    #5ns mem_clk = 1'b1;
    #5ns mem_clk = 1'b0;
endtask


///////////////////////////////////////////////////////////////////////////////////
//
////////////////////////////////////////////////////////////////////////////////////////////

// tarefa idenpendente para ler um arquivo de texto e gerar os blocos correspondentes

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
        if (num_bytes >= 4096)
            $fatal(1, "O arquivo excede 256 blocos");

        TEXT[num_bytes / 16][127 - 8*(num_bytes % 16) -: 8] = byte_read[7:0]; // insere e avança o bloco a cada 16 bytes (128 bits)
        num_bytes++;
        byte_read = $fgetc(fd);
    end
    $fclose(fd);

    // Preenchimento PKCS#7
    padding = 0;
    if (num_bytes < 4096) begin
        padding = 16 - (num_bytes % 16); // calcula quantos bytes de preenchimento serão adicionados
        for (int i = num_bytes % 16; i < 16; i++) // escreve até o fim do bloco
            TEXT[num_bytes / 16][127 - 8*i -: 8] = padding[7:0];
    end

    num_blocks = (num_bytes + padding) / 16;
endtask
