// Address Decoder Checker
// Comprehensive address decoding verification for NOC arbiter

class address_decoder_checker extends uvm_component;
    `uvm_component_utils(address_decoder_checker)
    
    // Analysis ports for monitoring all interfaces
    uvm_analysis_imp_m0 #(M0_seq_item, address_decoder_checker) m0_ap;
    uvm_analysis_imp_m1 #(M1_seq_item, address_decoder_checker) m1_ap;
    uvm_analysis_imp_s0 #(S0_seq_item, address_decoder_checker) s0_ap;
    uvm_analysis_imp_s1 #(S1_seq_item, address_decoder_checker) s1_ap;
    uvm_analysis_imp_s2 #(S2_seq_item, address_decoder_checker) s2_ap;
    uvm_analysis_imp_s3 #(S3_seq_item, address_decoder_checker) s3_ap;
    uvm_analysis_imp_s4 #(S4_seq_item, address_decoder_checker) s4_ap;
    uvm_analysis_imp_s5 #(S5_seq_item, address_decoder_checker) s5_ap;
    
    // Address range definitions
    typedef struct {
        logic[31:0] base_addr;
        logic[31:0] end_addr;
        string slave_name;
        int slave_id;
    } addr_range_t;
    
    addr_range_t addr_ranges[6];
    
    // Error counters
    int decode_errors = 0;
    int address_mismatch_errors = 0;
    int slave_selection_errors = 0;
    int address_boundary_errors = 0;
    int invalid_address_errors = 0;
    
    // Coverage groups
    covergroup address_decode_cg;
        aw_addr_range: coverpoint aw_addr[31:20] {
            bins slv0_range = {12'hA00};  // 0xA0000000-0xA0003FFF
            bins slv1_range = {12'hA00};  // 0xA0040000-0xA005FFFF
            bins apb_range  = {12'hA00};  // 0xA0060000-0xA0063FFF
            bins invalid    = default;
        }
        ar_addr_range: coverpoint ar_addr[31:20] {
            bins slv0_range = {12'hA00};
            bins slv1_range = {12'hA00};
            bins apb_range  = {12'hA00};
            bins invalid    = default;
        }
        aw_slave_select: coverpoint aw_slave_id {
            bins slv0 = {0};
            bins slv1 = {1};
            bins slv2 = {2};
            bins slv3 = {3};
            bins slv4 = {4};
            bins slv5 = {5};
            bins invalid = {6, 7};
        }
        ar_slave_select: coverpoint ar_slave_id {
            bins slv0 = {0};
            bins slv1 = {1};
            bins slv2 = {2};
            bins slv3 = {3};
            bins slv4 = {4};
            bins slv5 = {5};
            bins invalid = {6, 7};
        }
        aw_addr_offset: coverpoint aw_addr[19:0] {
            bins slv0_offset = {[0:16383]};  // 16KB range
            bins slv1_offset = {[0:131071]}; // 128KB range
            bins apb_offset  = {[0:4095]};   // 1KB range each
        }
        ar_addr_offset: coverpoint ar_addr[19:0] {
            bins slv0_offset = {[0:16383]};
            bins slv1_offset = {[0:131071]};
            bins apb_offset  = {[0:4095]};
        }
        
        // Cross coverage
        aw_addr_x_slave: cross aw_addr_range, aw_slave_select;
        ar_addr_x_slave: cross ar_addr_range, ar_slave_select;
    endgroup
    
    function new(string name = "address_decoder_checker", uvm_component parent = null);
        super.new(name, parent);
        m0_ap = new("m0_ap", this);
        m1_ap = new("m1_ap", this);
        s0_ap = new("s0_ap", this);
        s1_ap = new("s1_ap", this);
        s2_ap = new("s2_ap", this);
        s3_ap = new("s3_ap", this);
        s4_ap = new("s4_ap", this);
        s5_ap = new("s5_ap", this);
        
        // Initialize address ranges
        addr_ranges[0].base_addr = 32'hA0000000;
        addr_ranges[0].end_addr = 32'hA0003FFF;
        addr_ranges[0].slave_name = "S0";
        addr_ranges[0].slave_id = 0;
        
        addr_ranges[1].base_addr = 32'hA0040000;
        addr_ranges[1].end_addr = 32'hA005FFFF;
        addr_ranges[1].slave_name = "S1";
        addr_ranges[1].slave_id = 1;
        
        addr_ranges[2].base_addr = 32'hA0060000;
        addr_ranges[2].end_addr = 32'hA00603FF;
        addr_ranges[2].slave_name = "S2";
        addr_ranges[2].slave_id = 2;
        
        addr_ranges[3].base_addr = 32'hA0061000;
        addr_ranges[3].end_addr = 32'hA00613FF;
        addr_ranges[3].slave_name = "S3";
        addr_ranges[3].slave_id = 3;
        
        addr_ranges[4].base_addr = 32'hA0062000;
        addr_ranges[4].end_addr = 32'hA00623FF;
        addr_ranges[4].slave_name = "S4";
        addr_ranges[4].slave_id = 4;
        
        addr_ranges[5].base_addr = 32'hA0063000;
        addr_ranges[5].end_addr = 32'hA00633FF;
        addr_ranges[5].slave_name = "S5";
        addr_ranges[5].slave_id = 5;
        
        address_decode_cg = new();
    endfunction
    
    // Address decoder function
    function int decode_address(logic[31:0] addr);
        for (int i = 0; i < 6; i++) begin
            if (addr >= addr_ranges[i].base_addr && addr <= addr_ranges[i].end_addr) begin
                return addr_ranges[i].slave_id;
            end
        end
        return -1; // Invalid address
    endfunction
    
    // Check write address decoding
    function void check_aw_address(logic[31:0] aw_addr, int expected_slave, string master_name);
        int decoded_slave = decode_address(aw_addr);
        
        if (decoded_slave == -1) begin
            `uvm_error("ADDR_DECODER", $sformatf("Invalid address 0x%08h from %s", aw_addr, master_name))
            invalid_address_errors++;
        end else if (decoded_slave != expected_slave) begin
            `uvm_error("ADDR_DECODER", $sformatf("Address 0x%08h decoded to slave %0d, expected %0d from %s", 
                     aw_addr, decoded_slave, expected_slave, master_name))
            address_mismatch_errors++;
        end
        
        // Check address boundaries
        check_address_boundaries(aw_addr, decoded_slave, master_name);
        
        // Update coverage
        this.aw_addr = aw_addr;
        this.aw_slave_id = decoded_slave;
        address_decode_cg.sample();
    endfunction
    
    // Check read address decoding
    function void check_ar_address(logic[31:0] ar_addr, int expected_slave, string master_name);
        int decoded_slave = decode_address(ar_addr);
        
        if (decoded_slave == -1) begin
            `uvm_error("ADDR_DECODER", $sformatf("Invalid address 0x%08h from %s", ar_addr, master_name))
            invalid_address_errors++;
        end else if (decoded_slave != expected_slave) begin
            `uvm_error("ADDR_DECODER", $sformatf("Address 0x%08h decoded to slave %0d, expected %0d from %s", 
                     ar_addr, decoded_slave, expected_slave, master_name))
            address_mismatch_errors++;
        end
        
        // Check address boundaries
        check_address_boundaries(ar_addr, decoded_slave, master_name);
        
        // Update coverage
        this.ar_addr = ar_addr;
        this.ar_slave_id = decoded_slave;
        address_decode_cg.sample();
    endfunction
    
    // Check address boundaries
    function void check_address_boundaries(logic[31:0] addr, int slave_id, string master_name);
        if (slave_id >= 0 && slave_id < 6) begin
            // Check if address is at boundary conditions
            if (addr == addr_ranges[slave_id].base_addr) begin
                `uvm_info("ADDR_DECODER", $sformatf("Address at base boundary for %s: 0x%08h", 
                         addr_ranges[slave_id].slave_name, addr), UVM_HIGH)
            end
            
            if (addr == addr_ranges[slave_id].end_addr) begin
                `uvm_info("ADDR_DECODER", $sformatf("Address at end boundary for %s: 0x%08h", 
                         addr_ranges[slave_id].slave_name, addr), UVM_HIGH)
            end
            
            // Check for address overflow in burst transfers
            if (addr > addr_ranges[slave_id].end_addr) begin
                `uvm_error("ADDR_DECODER", $sformatf("Address 0x%08h exceeds range for %s (0x%08h-0x%08h) from %s", 
                         addr, addr_ranges[slave_id].slave_name, 
                         addr_ranges[slave_id].base_addr, addr_ranges[slave_id].end_addr, master_name))
                address_boundary_errors++;
            end
        end
    endfunction
    
    // Check slave selection logic
    function void check_slave_selection(logic[31:0] addr, int selected_slave, string master_name);
        int expected_slave = decode_address(addr);
        
        if (expected_slave != -1 && selected_slave != expected_slave) begin
            `uvm_error("ADDR_DECODER", $sformatf("Slave selection error: address 0x%08h should select slave %0d, but %0d selected from %s", 
                     addr, expected_slave, selected_slave, master_name))
            slave_selection_errors++;
        end
    endfunction
    
    // Check decode error responses
    function void check_decode_error_response(logic[31:0] addr, logic[1:0] resp, string master_name);
        int decoded_slave = decode_address(addr);
        
        if (decoded_slave == -1) begin
            // Should get DECERR response for invalid addresses
            if (resp != 2'b11) begin
                `uvm_error("ADDR_DECODER", $sformatf("Invalid address 0x%08h should get DECERR response, got 0x%02b from %s", 
                         addr, resp, master_name))
                decode_errors++;
            end
        end else begin
            // Should not get DECERR for valid addresses
            if (resp == 2'b11) begin
                `uvm_error("ADDR_DECODER", $sformatf("Valid address 0x%08h got DECERR response from %s", 
                         addr, master_name))
                decode_errors++;
            end
        end
    endfunction
    
    // Check burst address progression
    function void check_burst_address_progression(logic[31:0] start_addr, logic[3:0] len, 
                                                  logic[1:0] burst, logic[2:0] size, 
                                                  logic[31:0] current_addr, int beat_count);
        logic[31:0] expected_addr;
        
        case (burst)
            2'b00: begin // FIXED
                expected_addr = start_addr;
            end
            2'b01: begin // INCR
                expected_addr = start_addr + (beat_count << size);
            end
            2'b10: begin // WRAP
                logic[31:0] wrap_boundary = (1 << (size + $clog2(len + 1)));
                expected_addr = (start_addr + (beat_count << size)) & ~(wrap_boundary - 1) | 
                               (start_addr & (wrap_boundary - 1));
            end
        endcase
        
        if (current_addr != expected_addr) begin
            `uvm_error("ADDR_DECODER", $sformatf("Burst address progression error: expected 0x%08h, got 0x%08h at beat %0d", 
                     expected_addr, current_addr, beat_count))
            address_boundary_errors++;
        end
    endfunction
    
    // Analysis port implementations
    function void write_m0(M0_seq_item item);
        if (item.M0_AWVALID && item.M0_AWREADY) begin
            check_aw_address(item.M0_AWADDR, -1, "M0"); // -1 means check against all slaves
        end
        if (item.M0_ARVALID && item.M0_ARREADY) begin
            check_ar_address(item.M0_ARADDR, -1, "M0");
        end
        if (item.M0_BVALID && item.M0_BREADY) begin
            check_decode_error_response(item.M0_AWADDR, item.M0_BRESP, "M0");
        end
        if (item.M0_RVALID && item.M0_RREADY) begin
            check_decode_error_response(item.M0_ARADDR, item.M0_RRESP, "M0");
        end
    endfunction
    
    function void write_m1(M1_seq_item item);
        if (item.M1_AWVALID && item.M1_AWREADY) begin
            check_aw_address(item.M1_AWADDR, -1, "M1");
        end
        if (item.M1_ARVALID && item.M1_ARREADY) begin
            check_ar_address(item.M1_ARADDR, -1, "M1");
        end
        if (item.M1_BVALID && item.M1_BREADY) begin
            check_decode_error_response(item.M1_AWADDR, item.M1_BRESP, "M1");
        end
        if (item.M1_RVALID && item.M1_RREADY) begin
            check_decode_error_response(item.M1_ARADDR, item.M1_RRESP, "M1");
        end
    endfunction
    
    function void write_s0(S0_seq_item item);
        if (item.S0_AWVALID && item.S0_AWREADY) begin
            check_slave_selection(item.S0_AWADDR, 0, "S0");
        end
        if (item.S0_ARVALID && item.S0_ARREADY) begin
            check_slave_selection(item.S0_ARADDR, 0, "S0");
        end
    endfunction
    
    function void write_s1(S1_seq_item item);
        if (item.S1_AWVALID && item.S1_AWREADY) begin
            check_slave_selection(item.S1_AWADDR, 1, "S1");
        end
        if (item.S1_ARVALID && item.S1_ARREADY) begin
            check_slave_selection(item.S1_ARADDR, 1, "S1");
        end
    endfunction
    
    function void write_s2(S2_seq_item item);
        if (item.S2_PSEL && item.S2_PENABLE) begin
            check_slave_selection(item.S2_PADDR, 2, "S2");
        end
    endfunction
    
    function void write_s3(S3_seq_item item);
        if (item.S3_PSEL && item.S3_PENABLE) begin
            check_slave_selection(item.S3_PADDR, 3, "S3");
        end
    endfunction
    
    function void write_s4(S4_seq_item item);
        if (item.S4_PSEL && item.S4_PENABLE) begin
            check_slave_selection(item.S4_PADDR, 4, "S4");
        end
    endfunction
    
    function void write_s5(S5_seq_item item);
        if (item.S5_PSEL && item.S5_PENABLE) begin
            check_slave_selection(item.S5_PADDR, 5, "S5");
        end
    endfunction
    
    // Report function
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("ADDR_DECODER", $sformatf("Decode Errors: %0d", decode_errors), UVM_MEDIUM)
        `uvm_info("ADDR_DECODER", $sformatf("Address Mismatch Errors: %0d", address_mismatch_errors), UVM_MEDIUM)
        `uvm_info("ADDR_DECODER", $sformatf("Slave Selection Errors: %0d", slave_selection_errors), UVM_MEDIUM)
        `uvm_info("ADDR_DECODER", $sformatf("Address Boundary Errors: %0d", address_boundary_errors), UVM_MEDIUM)
        `uvm_info("ADDR_DECODER", $sformatf("Invalid Address Errors: %0d", invalid_address_errors), UVM_MEDIUM)
    endfunction
    
    // Coverage variables
    logic[31:0] aw_addr, ar_addr;
    int aw_slave_id, ar_slave_id;
    
endclass
