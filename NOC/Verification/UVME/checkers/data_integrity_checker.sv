// Data Integrity Checker
// Comprehensive data integrity verification for NOC arbiter

class data_integrity_checker extends uvm_component;
    `uvm_component_utils(data_integrity_checker)
    
    // Analysis ports for monitoring all interfaces
    uvm_analysis_imp_m0 #(M0_seq_item, data_integrity_checker) m0_ap;
    uvm_analysis_imp_m1 #(M1_seq_item, data_integrity_checker) m1_ap;
    uvm_analysis_imp_s0 #(S0_seq_item, data_integrity_checker) s0_ap;
    uvm_analysis_imp_s1 #(S1_seq_item, data_integrity_checker) s1_ap;
    uvm_analysis_imp_s2 #(S2_seq_item, data_integrity_checker) s2_ap;
    uvm_analysis_imp_s3 #(S3_seq_item, data_integrity_checker) s3_ap;
    uvm_analysis_imp_s4 #(S4_seq_item, data_integrity_checker) s4_ap;
    uvm_analysis_imp_s5 #(S5_seq_item, data_integrity_checker) s5_ap;
    
    // Data storage for comparison
    typedef struct {
        logic[31:0] addr;
        logic[31:0] data;
        logic[3:0] strb;
        logic[1:0] resp;
        time timestamp;
        int master_id;
        int slave_id;
        int beat_count;
        int total_beats;
    } write_transaction_t;
    
    typedef struct {
        logic[31:0] addr;
        logic[31:0] data;
        logic[1:0] resp;
        time timestamp;
        int master_id;
        int slave_id;
        int beat_count;
        int total_beats;
    } read_transaction_t;
    
    write_transaction_t write_queue[$];
    read_transaction_t read_queue[$];
    
    // Error counters
    int data_corruption_errors = 0;
    int write_strobe_errors = 0;
    int read_data_errors = 0;
    int response_errors = 0;
    int beat_count_errors = 0;
    int transaction_mismatch_errors = 0;
    int timing_violations = 0;
    
    // Coverage groups
    covergroup data_integrity_cg;
        write_data_pattern: coverpoint write_data {
            bins all_zeros = {32'h00000000};
            bins all_ones = {32'hFFFFFFFF};
            bins alternating = {32'hAAAAAAAA, 32'h55555555};
            bins incrementing = {32'h00000001, 32'h00000002, 32'h00000003, 32'h00000004};
            bins decrementing = {32'hFFFFFFFF, 32'hFFFFFFFE, 32'hFFFFFFFD, 32'hFFFFFFFC};
            bins random = default;
        }
        read_data_pattern: coverpoint read_data {
            bins all_zeros = {32'h00000000};
            bins all_ones = {32'hFFFFFFFF};
            bins alternating = {32'hAAAAAAAA, 32'h55555555};
            bins incrementing = {32'h00000001, 32'h00000002, 32'h00000003, 32'h00000004};
            bins decrementing = {32'hFFFFFFFF, 32'hFFFFFFFE, 32'hFFFFFFFD, 32'hFFFFFFFC};
            bins random = default;
        }
        write_strobe: coverpoint write_strb {
            bins byte0 = {4'b0001};
            bins byte1 = {4'b0010};
            bins byte2 = {4'b0100};
            bins byte3 = {4'b1000};
            bins halfword_low = {4'b0011};
            bins halfword_high = {4'b1100};
            bins word = {4'b1111};
            bins partial = {4'b0101, 4'b1010, 4'b1101, 4'b0111, 4'b1110};
        }
        response_codes: coverpoint response_code {
            bins okay = {0};
            bins exokay = {1};
            bins slverr = {2};
            bins decerr = {3};
        }
        beat_count: coverpoint beat_count {
            bins single = {1};
            bins burst_4 = {4};
            bins burst_8 = {8};
            bins burst_16 = {16};
        }
        
        // Cross coverage
        write_data_x_strobe: cross write_data_pattern, write_strobe;
        read_data_x_response: cross read_data_pattern, response_codes;
        beat_count_x_response: cross beat_count, response_codes;
    endgroup
    
    function new(string name = "data_integrity_checker", uvm_component parent = null);
        super.new(name, parent);
        m0_ap = new("m0_ap", this);
        m1_ap = new("m1_ap", this);
        s0_ap = new("s0_ap", this);
        s1_ap = new("s1_ap", this);
        s2_ap = new("s2_ap", this);
        s3_ap = new("s3_ap", this);
        s4_ap = new("s4_ap", this);
        s5_ap = new("s5_ap", this);
        data_integrity_cg = new();
    endfunction
    
    // Check write data integrity
    function void check_write_data_integrity(logic[31:0] addr, logic[31:0] data, logic[3:0] strb, 
                                             int master_id, int slave_id, int beat_count, int total_beats);
        write_transaction_t write_trans;
        write_trans.addr = addr;
        write_trans.data = data;
        write_trans.strb = strb;
        write_trans.master_id = master_id;
        write_trans.slave_id = slave_id;
        write_trans.beat_count = beat_count;
        write_trans.total_beats = total_beats;
        write_trans.timestamp = $time;
        
        // Check write strobe validity
        check_write_strobe_validity(strb, addr[1:0]);
        
        // Check data consistency across beats
        if (beat_count > 1) begin
            check_burst_data_consistency(write_trans);
        end
        
        // Store transaction for later verification
        write_queue.push_back(write_trans);
        
        // Update coverage
        this.write_data = data;
        this.write_strb = strb;
        this.beat_count = beat_count;
        data_integrity_cg.sample();
    endfunction
    
    // Check read data integrity
    function void check_read_data_integrity(logic[31:0] addr, logic[31:0] data, logic[1:0] resp,
                                            int master_id, int slave_id, int beat_count, int total_beats);
        read_transaction_t read_trans;
        read_trans.addr = addr;
        read_trans.data = data;
        read_trans.resp = resp;
        read_trans.master_id = master_id;
        read_trans.slave_id = slave_id;
        read_trans.beat_count = beat_count;
        read_trans.total_beats = total_beats;
        read_trans.timestamp = $time;
        
        // Check response validity
        check_response_validity(resp, slave_id);
        
        // Check data consistency across beats
        if (beat_count > 1) begin
            check_burst_read_consistency(read_trans);
        end
        
        // Store transaction for later verification
        read_queue.push_back(read_trans);
        
        // Update coverage
        this.read_data = data;
        this.response_code = resp;
        this.beat_count = beat_count;
        data_integrity_cg.sample();
    endfunction
    
    // Check write strobe validity
    function void check_write_strobe_validity(logic[3:0] strb, logic[1:0] addr_lower);
        // Check that write strobes are aligned with address
        case (addr_lower)
            2'b00: begin
                // All strobes can be active
            end
            2'b01: begin
                if (strb[0] != 1'b0) begin
                    `uvm_error("DATA_INTEGRITY", "Write strobe misaligned with address")
                    write_strobe_errors++;
                end
            end
            2'b10: begin
                if (strb[1:0] != 2'b00) begin
                    `uvm_error("DATA_INTEGRITY", "Write strobe misaligned with address")
                    write_strobe_errors++;
                end
            end
            2'b11: begin
                if (strb[2:0] != 3'b000) begin
                    `uvm_error("DATA_INTEGRITY", "Write strobe misaligned with address")
                    write_strobe_errors++;
                end
            end
        endcase
        
        // Check for invalid strobe patterns
        if (strb == 4'b0000) begin
            `uvm_warning("DATA_INTEGRITY", "Write strobe is all zeros - no data will be written")
        end
    endfunction
    
    // Check response validity
    function void check_response_validity(logic[1:0] resp, int slave_id);
        // Check response code validity
        if (resp > 2'b11) begin
            `uvm_error("DATA_INTEGRITY", "Invalid response code")
            response_errors++;
        end
        
        // Check for appropriate response based on slave
        case (slave_id)
            0, 1: begin // AXI slaves
                if (resp == 2'b11) begin // DECERR
                    `uvm_warning("DATA_INTEGRITY", "AXI slave returned DECERR - check address decoding")
                end
            end
            2, 3, 4, 5: begin // APB slaves
                if (resp == 2'b11) begin // DECERR
                    `uvm_warning("DATA_INTEGRITY", "APB slave returned DECERR - check address decoding")
                end
            end
        endcase
    endfunction
    
    // Check burst data consistency
    function void check_burst_data_consistency(write_transaction_t current_trans);
        // Find previous beats of the same transaction
        foreach (write_queue[i]) begin
            if (write_queue[i].addr == current_trans.addr && 
                write_queue[i].master_id == current_trans.master_id &&
                write_queue[i].slave_id == current_trans.slave_id &&
                write_queue[i].beat_count < current_trans.beat_count) begin
                
                // Check for data corruption
                if (write_queue[i].data == current_trans.data && 
                    write_queue[i].beat_count != current_trans.beat_count) begin
                    `uvm_warning("DATA_INTEGRITY", "Identical data in different beats of burst")
                end
                
                // Check for expected data patterns
                check_expected_data_patterns(write_queue[i], current_trans);
            end
        end
    endfunction
    
    // Check burst read consistency
    function void check_burst_read_consistency(read_transaction_t current_trans);
        // Find previous beats of the same transaction
        foreach (read_queue[i]) begin
            if (read_queue[i].addr == current_trans.addr && 
                read_queue[i].master_id == current_trans.master_id &&
                read_queue[i].slave_id == current_trans.slave_id &&
                read_queue[i].beat_count < current_trans.beat_count) begin
                
                // Check for data corruption
                if (read_queue[i].data == current_trans.data && 
                    read_queue[i].beat_count != current_trans.beat_count) begin
                    `uvm_warning("DATA_INTEGRITY", "Identical data in different beats of read burst")
                end
                
                // Check for expected read patterns
                check_expected_read_patterns(read_queue[i], current_trans);
            end
        end
    endfunction
    
    // Check expected data patterns
    function void check_expected_data_patterns(write_transaction_t prev_trans, write_transaction_t curr_trans);
        // Check for incrementing pattern
        if (prev_trans.data + 1 == curr_trans.data) begin
            `uvm_info("DATA_INTEGRITY", "Incrementing data pattern detected", UVM_HIGH)
        end
        
        // Check for decrementing pattern
        if (prev_trans.data - 1 == curr_trans.data) begin
            `uvm_info("DATA_INTEGRITY", "Decrementing data pattern detected", UVM_HIGH)
        end
        
        // Check for alternating pattern
        if ((prev_trans.data == 32'hAAAAAAAA && curr_trans.data == 32'h55555555) ||
            (prev_trans.data == 32'h55555555 && curr_trans.data == 32'hAAAAAAAA)) begin
            `uvm_info("DATA_INTEGRITY", "Alternating data pattern detected", UVM_HIGH)
        end
    endfunction
    
    // Check expected read patterns
    function void check_expected_read_patterns(read_transaction_t prev_trans, read_transaction_t curr_trans);
        // Similar to write patterns but for read data
        if (prev_trans.data + 1 == curr_trans.data) begin
            `uvm_info("DATA_INTEGRITY", "Incrementing read data pattern detected", UVM_HIGH)
        end
        
        if (prev_trans.data - 1 == curr_trans.data) begin
            `uvm_info("DATA_INTEGRITY", "Decrementing read data pattern detected", UVM_HIGH)
        end
    endfunction
    
    // Check write-read data consistency
    function void check_write_read_consistency();
        foreach (write_queue[i]) begin
            foreach (read_queue[j]) begin
                if (write_queue[i].addr == read_queue[j].addr &&
                    write_queue[i].slave_id == read_queue[j].slave_id &&
                    read_queue[j].timestamp > write_queue[i].timestamp) begin
                    
                    // Check if read data matches written data
                    if (write_queue[i].data != read_queue[j].data) begin
                        `uvm_error("DATA_INTEGRITY", $sformatf("Write-read data mismatch: wrote 0x%08h, read 0x%08h at addr 0x%08h", 
                                 write_queue[i].data, read_queue[j].data, write_queue[i].addr))
                        data_corruption_errors++;
                    end
                end
            end
        end
    endfunction
    
    // Check beat count consistency
    function void check_beat_count_consistency(int expected_beats, int actual_beats, string transaction_type);
        if (expected_beats != actual_beats) begin
            `uvm_error("DATA_INTEGRITY", $sformatf("Beat count mismatch in %s: expected %0d, got %0d", 
                     transaction_type, expected_beats, actual_beats))
            beat_count_errors++;
        end
    endfunction
    
    // Check transaction timing
    function void check_transaction_timing(time start_time, time end_time, int min_cycles, int max_cycles);
        int actual_cycles = (end_time - start_time) / 10; // Assuming 10ns clock period
        
        if (actual_cycles < min_cycles) begin
            `uvm_warning("DATA_INTEGRITY", $sformatf("Transaction completed too quickly: %0d cycles (min: %0d)", 
                      actual_cycles, min_cycles))
        end
        
        if (actual_cycles > max_cycles) begin
            `uvm_error("DATA_INTEGRITY", $sformatf("Transaction took too long: %0d cycles (max: %0d)", 
                      actual_cycles, max_cycles))
            timing_violations++;
        end
    endfunction
    
    // Analysis port implementations
    function void write_m0(M0_seq_item item);
        if (item.M0_WVALID && item.M0_WREADY) begin
            check_write_data_integrity(item.M0_AWADDR, item.M0_WDATA, item.M0_WSTRB, 
                                      0, -1, 0, item.M0_AWLEN + 1);
        end
        if (item.M0_RVALID && item.M0_RREADY) begin
            check_read_data_integrity(item.M0_ARADDR, item.M0_RDATA, item.M0_RRESP,
                                     0, -1, 0, item.M0_ARLEN + 1);
        end
    endfunction
    
    function void write_m1(M1_seq_item item);
        if (item.M1_WVALID && item.M1_WREADY) begin
            check_write_data_integrity(item.M1_AWADDR, item.M1_WDATA, item.M1_WSTRB, 
                                      1, -1, 0, item.M1_AWLEN + 1);
        end
        if (item.M1_RVALID && item.M1_RREADY) begin
            check_read_data_integrity(item.M1_ARADDR, item.M1_RDATA, item.M1_RRESP,
                                     1, -1, 0, item.M1_ARLEN + 1);
        end
    endfunction
    
    function void write_s0(S0_seq_item item);
        if (item.S0_WVALID && item.S0_WREADY) begin
            check_write_data_integrity(item.S0_AWADDR, item.S0_WDATA, item.S0_WSTRB, 
                                      -1, 0, 0, item.S0_AWLEN + 1);
        end
        if (item.S0_RVALID && item.S0_RREADY) begin
            check_read_data_integrity(item.S0_ARADDR, item.S0_RDATA, item.S0_RRESP,
                                     -1, 0, 0, item.S0_ARLEN + 1);
        end
    endfunction
    
    function void write_s1(S1_seq_item item);
        if (item.S1_WVALID && item.S1_WREADY) begin
            check_write_data_integrity(item.S1_AWADDR, item.S1_WDATA, item.S1_WSTRB, 
                                      -1, 1, 0, item.S1_AWLEN + 1);
        end
        if (item.S1_RVALID && item.S1_RREADY) begin
            check_read_data_integrity(item.S1_ARADDR, item.S1_RDATA, item.S1_RRESP,
                                     -1, 1, 0, item.S1_ARLEN + 1);
        end
    endfunction
    
    function void write_s2(S2_seq_item item);
        if (item.S2_PSEL && item.S2_PENABLE && item.S2_PREADY) begin
            if (item.S2_PWRITE) begin
                check_write_data_integrity(item.S2_PADDR, item.S2_PDATA, item.S2_PSTRB, 
                                          -1, 2, 0, 1);
            end else begin
                check_read_data_integrity(item.S2_PADDR, item.S2_PRDATA, 
                                         item.S2_PSLVERR ? 2'b10 : 2'b00,
                                         -1, 2, 0, 1);
            end
        end
    endfunction
    
    function void write_s3(S3_seq_item item);
        if (item.S3_PSEL && item.S3_PENABLE && item.S3_PREADY) begin
            if (item.S3_PWRITE) begin
                check_write_data_integrity(item.S3_PADDR, item.S3_PDATA, item.S3_PSTRB, 
                                          -1, 3, 0, 1);
            end else begin
                check_read_data_integrity(item.S3_PADDR, item.S3_PRDATA, 
                                         item.S3_PSLVERR ? 2'b10 : 2'b00,
                                         -1, 3, 0, 1);
            end
        end
    endfunction
    
    function void write_s4(S4_seq_item item);
        if (item.S4_PSEL && item.S4_PENABLE && item.S4_PREADY) begin
            if (item.S4_PWRITE) begin
                check_write_data_integrity(item.S4_PADDR, item.S4_PDATA, item.S4_PSTRB, 
                                          -1, 4, 0, 1);
            end else begin
                check_read_data_integrity(item.S4_PADDR, item.S4_PRDATA, 
                                         item.S4_PSLVERR ? 2'b10 : 2'b00,
                                         -1, 4, 0, 1);
            end
        end
    endfunction
    
    function void write_s5(S5_seq_item item);
        if (item.S5_PSEL && item.S5_PENABLE && item.S5_PREADY) begin
            if (item.S5_PWRITE) begin
                check_write_data_integrity(item.S5_PADDR, item.S5_PDATA, item.S5_PSTRB, 
                                          -1, 5, 0, 1);
            end else begin
                check_read_data_integrity(item.S5_PADDR, item.S5_PRDATA, 
                                         item.S5_PSLVERR ? 2'b10 : 2'b00,
                                         -1, 5, 0, 1);
            end
        end
    endfunction
    
    // Periodic consistency check
    task run_phase(uvm_phase phase);
        super.run_phase(phase);
        forever begin
            #1000; // Check every 1000ns
            check_write_read_consistency();
        end
    endtask
    
    // Report function
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("DATA_INTEGRITY", $sformatf("Data Corruption Errors: %0d", data_corruption_errors), UVM_MEDIUM)
        `uvm_info("DATA_INTEGRITY", $sformatf("Write Strobe Errors: %0d", write_strobe_errors), UVM_MEDIUM)
        `uvm_info("DATA_INTEGRITY", $sformatf("Read Data Errors: %0d", read_data_errors), UVM_MEDIUM)
        `uvm_info("DATA_INTEGRITY", $sformatf("Response Errors: %0d", response_errors), UVM_MEDIUM)
        `uvm_info("DATA_INTEGRITY", $sformatf("Beat Count Errors: %0d", beat_count_errors), UVM_MEDIUM)
        `uvm_info("DATA_INTEGRITY", $sformatf("Transaction Mismatch Errors: %0d", transaction_mismatch_errors), UVM_MEDIUM)
        `uvm_info("DATA_INTEGRITY", $sformatf("Timing Violations: %0d", timing_violations), UVM_MEDIUM)
    endfunction
    
    // Coverage variables
    logic[31:0] write_data, read_data;
    logic[3:0] write_strb;
    logic[1:0] response_code;
    int beat_count;
    
endclass
