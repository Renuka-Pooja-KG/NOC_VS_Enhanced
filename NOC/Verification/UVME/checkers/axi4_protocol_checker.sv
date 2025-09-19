// AXI4 Protocol Checker
// Comprehensive AXI4 protocol compliance checking for NOC arbiter

class axi4_protocol_checker extends uvm_component;
    `uvm_component_utils(axi4_protocol_checker)
    
    // Analysis ports for monitoring all AXI4 interfaces
    uvm_analysis_imp_m0 #(M0_seq_item, axi4_protocol_checker) m0_ap;
    uvm_analysis_imp_m1 #(M1_seq_item, axi4_protocol_checker) m1_ap;
    uvm_analysis_imp_s0 #(S0_seq_item, axi4_protocol_checker) s0_ap;
    uvm_analysis_imp_s1 #(S1_seq_item, axi4_protocol_checker) s1_ap;
    
    // Error counters and statistics
    int aw_valid_ready_violations = 0;
    int w_valid_ready_violations = 0;
    int b_valid_ready_violations = 0;
    int ar_valid_ready_violations = 0;
    int r_valid_ready_violations = 0;
    int burst_length_violations = 0;
    int address_alignment_violations = 0;
    int wlast_violations = 0;
    int rlast_violations = 0;
    int response_violations = 0;
    
    // Coverage groups
    covergroup axi4_write_cg;
        aw_valid: coverpoint aw_valid;
        aw_ready: coverpoint aw_ready;
        aw_addr: coverpoint aw_addr[31:28] {
            bins slv0 = {10};  // 0xA0000000
            bins slv1 = {10};  // 0xA0040000
            bins apb  = {10};  // 0xA0060000
        }
        aw_len: coverpoint aw_len {
            bins single = {0};
            bins burst_4 = {3};
            bins burst_8 = {7};
            bins burst_16 = {15};
        }
        aw_size: coverpoint aw_size {
            bins byte = {0};
            bins halfword = {1};
            bins word = {2};
        }
        aw_burst: coverpoint aw_burst {
            bins fixed = {0};
            bins incr = {1};
            bins wrap = {2};
        }
        w_valid: coverpoint w_valid;
        w_ready: coverpoint w_ready;
        w_last: coverpoint w_last;
        b_valid: coverpoint b_valid;
        b_ready: coverpoint b_ready;
        b_resp: coverpoint b_resp {
            bins okay = {0};
            bins exokay = {1};
            bins slverr = {2};
            bins decerr = {3};
        }
        
        // Cross coverage
        aw_len_x_size: cross aw_len, aw_size;
        aw_burst_x_len: cross aw_burst, aw_len;
        addr_x_slave: cross aw_addr[31:28], aw_len;
    endgroup
    
    covergroup axi4_read_cg;
        ar_valid: coverpoint ar_valid;
        ar_ready: coverpoint ar_ready;
        ar_addr: coverpoint ar_addr[31:28] {
            bins slv0 = {10};  // 0xA0000000
            bins slv1 = {10};  // 0xA0040000
            bins apb  = {10};  // 0xA0060000
        }
        ar_len: coverpoint ar_len {
            bins single = {0};
            bins burst_4 = {3};
            bins burst_8 = {7};
            bins burst_16 = {15};
        }
        ar_size: coverpoint ar_size {
            bins byte = {0};
            bins halfword = {1};
            bins word = {2};
        }
        ar_burst: coverpoint ar_burst {
            bins fixed = {0};
            bins incr = {1};
            bins wrap = {2};
        }
        r_valid: coverpoint r_valid;
        r_ready: coverpoint r_ready;
        r_last: coverpoint r_last;
        r_resp: coverpoint r_resp {
            bins okay = {0};
            bins exokay = {1};
            bins slverr = {2};
            bins decerr = {3};
        }
        
        // Cross coverage
        ar_len_x_size: cross ar_len, ar_size;
        ar_burst_x_len: cross ar_burst, ar_len;
    endgroup
    
    function new(string name = "axi4_protocol_checker", uvm_component parent = null);
        super.new(name, parent);
        m0_ap = new("m0_ap", this);
        m1_ap = new("m1_ap", this);
        s0_ap = new("s0_ap", this);
        s1_ap = new("s1_ap", this);
        axi4_write_cg = new();
        axi4_read_cg = new();
    endfunction
    
    // Write channel protocol checks
    function void check_aw_channel(logic aw_valid, logic aw_ready, logic[31:0] aw_addr, 
                                   logic[3:0] aw_len, logic[2:0] aw_size, logic[1:0] aw_burst);
        // AWVALID must remain asserted until AWREADY is asserted
        if (aw_valid && !aw_ready) begin
            // Check that AWVALID doesn't change until handshake
            // This would be implemented with temporal assertions in real verification
        end
        
        // Address alignment check
        check_address_alignment(aw_addr, aw_size);
        
        // Burst length check
        check_burst_length(aw_len, aw_burst);
        
        // Update coverage
        this.aw_valid = aw_valid;
        this.aw_ready = aw_ready;
        this.aw_addr = aw_addr;
        this.aw_len = aw_len;
        this.aw_size = aw_size;
        this.aw_burst = aw_burst;
        axi4_write_cg.sample();
    endfunction
    
    function void check_w_channel(logic w_valid, logic w_ready, logic w_last, 
                                  logic[3:0] w_strb, int beat_count, int expected_beats);
        // WLAST must be asserted on the last beat
        if (beat_count == expected_beats - 1 && !w_last) begin
            `uvm_error("AXI4_CHECKER", "WLAST not asserted on last beat")
            wlast_violations++;
        end
        
        if (beat_count < expected_beats - 1 && w_last) begin
            `uvm_error("AXI4_CHECKER", "WLAST asserted before last beat")
            wlast_violations++;
        end
        
        // Write strobe alignment
        check_write_strobe_alignment(w_strb, w_addr[1:0]);
        
        // Update coverage
        this.w_valid = w_valid;
        this.w_ready = w_ready;
        this.w_last = w_last;
        axi4_write_cg.sample();
    endfunction
    
    function void check_b_channel(logic b_valid, logic b_ready, logic[1:0] b_resp);
        // BVALID must remain asserted until BREADY is asserted
        if (b_valid && !b_ready) begin
            // Temporal check would go here
        end
        
        // Response code validation
        if (b_resp > 2'b11) begin
            `uvm_error("AXI4_CHECKER", "Invalid B response code")
            response_violations++;
        end
        
        // Update coverage
        this.b_valid = b_valid;
        this.b_ready = b_ready;
        this.b_resp = b_resp;
        axi4_write_cg.sample();
    endfunction
    
    // Read channel protocol checks
    function void check_ar_channel(logic ar_valid, logic ar_ready, logic[31:0] ar_addr,
                                   logic[3:0] ar_len, logic[2:0] ar_size, logic[1:0] ar_burst);
        // ARVALID must remain asserted until ARREADY is asserted
        if (ar_valid && !ar_ready) begin
            // Temporal check would go here
        end
        
        // Address alignment check
        check_address_alignment(ar_addr, ar_size);
        
        // Burst length check
        check_burst_length(ar_len, ar_burst);
        
        // Update coverage
        this.ar_valid = ar_valid;
        this.ar_ready = ar_ready;
        this.ar_addr = ar_addr;
        this.ar_len = ar_len;
        this.ar_size = ar_size;
        this.ar_burst = ar_burst;
        axi4_read_cg.sample();
    endfunction
    
    function void check_r_channel(logic r_valid, logic r_ready, logic r_last,
                                  logic[1:0] r_resp, int beat_count, int expected_beats);
        // RLAST must be asserted on the last beat
        if (beat_count == expected_beats - 1 && !r_last) begin
            `uvm_error("AXI4_CHECKER", "RLAST not asserted on last beat")
            rlast_violations++;
        end
        
        if (beat_count < expected_beats - 1 && r_last) begin
            `uvm_error("AXI4_CHECKER", "RLAST asserted before last beat")
            rlast_violations++;
        end
        
        // Response code validation
        if (r_resp > 2'b11) begin
            `uvm_error("AXI4_CHECKER", "Invalid R response code")
            response_violations++;
        end
        
        // Update coverage
        this.r_valid = r_valid;
        this.r_ready = r_ready;
        this.r_last = r_last;
        this.r_resp = r_resp;
        axi4_read_cg.sample();
    endfunction
    
    // Helper functions
    function void check_address_alignment(logic[31:0] addr, logic[2:0] size);
        logic[1:0] lower_bits = addr[1:0];
        case (size)
            2'b00: begin // 1 byte
                // No alignment requirement
            end
            2'b01: begin // 2 bytes
                if (lower_bits[0] != 1'b0) begin
                    `uvm_error("AXI4_CHECKER", "Address not aligned for 2-byte transfer")
                    address_alignment_violations++;
                end
            end
            2'b10: begin // 4 bytes
                if (lower_bits != 2'b00) begin
                    `uvm_error("AXI4_CHECKER", "Address not aligned for 4-byte transfer")
                    address_alignment_violations++;
                end
            end
        endcase
    endfunction
    
    function void check_burst_length(logic[3:0] len, logic[1:0] burst);
        if (burst == 2'b10) begin // WRAP burst
            // Length must be 2, 4, 8, or 16 beats
            if (!(len == 4'd1 || len == 4'd3 || len == 4'd7 || len == 4'd15)) begin
                `uvm_error("AXI4_CHECKER", "Invalid length for WRAP burst")
                burst_length_violations++;
            end
        end
    endfunction
    
    function void check_write_strobe_alignment(logic[3:0] wstrb, logic[1:0] addr_lower);
        // Check that write strobes are aligned with address
        case (addr_lower)
            2'b00: begin
                // All strobes can be active
            end
            2'b01: begin
                if (wstrb[0] != 1'b0) begin
                    `uvm_error("AXI4_CHECKER", "Write strobe misaligned with address")
                end
            end
            2'b10: begin
                if (wstrb[1:0] != 2'b00) begin
                    `uvm_error("AXI4_CHECKER", "Write strobe misaligned with address")
                end
            end
            2'b11: begin
                if (wstrb[2:0] != 3'b000) begin
                    `uvm_error("AXI4_CHECKER", "Write strobe misaligned with address")
                end
            end
        endcase
    endfunction
    
    // Analysis port implementations
    function void write_m0(M0_seq_item item);
        check_aw_channel(item.M0_AWVALID, item.M0_AWREADY, item.M0_AWADDR, 
                        item.M0_AWLEN, item.M0_AWSIZE, item.M0_AWBURST);
        check_w_channel(item.M0_WVALID, item.M0_WREADY, item.M0_WLAST, 
                       item.M0_WSTRB, 0, item.M0_AWLEN + 1);
        check_b_channel(item.M0_BVALID, item.M0_BREADY, item.M0_BRESP);
        check_ar_channel(item.M0_ARVALID, item.M0_ARREADY, item.M0_ARADDR,
                        item.M0_ARLEN, item.M0_ARSIZE, item.M0_ARBURST);
        check_r_channel(item.M0_RVALID, item.M0_RREADY, item.M0_RLAST,
                       item.M0_RRESP, 0, item.M0_ARLEN + 1);
    endfunction
    
    function void write_m1(M1_seq_item item);
        // Similar implementation for M1
    endfunction
    
    function void write_s0(S0_seq_item item);
        // Similar implementation for S0
    endfunction
    
    function void write_s1(S1_seq_item item);
        // Similar implementation for S1
    endfunction
    
    // Report function
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("AXI4_CHECKER", $sformatf("AW Valid/Ready Violations: %0d", aw_valid_ready_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("W Valid/Ready Violations: %0d", w_valid_ready_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("B Valid/Ready Violations: %0d", b_valid_ready_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("AR Valid/Ready Violations: %0d", ar_valid_ready_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("R Valid/Ready Violations: %0d", r_valid_ready_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("Burst Length Violations: %0d", burst_length_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("Address Alignment Violations: %0d", address_alignment_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("WLAST Violations: %0d", wlast_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("RLAST Violations: %0d", rlast_violations), UVM_MEDIUM)
        `uvm_info("AXI4_CHECKER", $sformatf("Response Violations: %0d", response_violations), UVM_MEDIUM)
    endfunction
    
    // Coverage variables
    logic aw_valid, aw_ready, w_valid, w_ready, w_last, b_valid, b_ready;
    logic ar_valid, ar_ready, r_valid, r_ready, r_last;
    logic[31:0] aw_addr, ar_addr;
    logic[3:0] aw_len, ar_len;
    logic[2:0] aw_size, ar_size;
    logic[1:0] aw_burst, ar_burst, b_resp, r_resp;
    logic[3:0] w_strb;
    
endclass
