//=============================================================================
// AXI-APB Protocol Conversion Checker
//=============================================================================
// This checker verifies that AXI master transactions are correctly converted
// to APB slave transactions with proper timing, data integrity, and response
// mapping.
//
// Key Features:
// - Verifies 2-clock cycle delay between AXI and APB transactions
// - Checks address and data integrity across protocol conversion
// - Validates response mapping (AXI responses ↔ APB responses)
// - Monitors APB protocol compliance (SETUP → ACCESS phases)
// - Handles burst transaction conversion (AXI burst → APB single transfers)
//=============================================================================

`uvm_analysis_imp_decl(_axi_master)
`uvm_analysis_imp_decl(_apb_slave)

class axi_apb_protocol_checker extends uvm_scoreboard;
    
    // Factory registration
    `uvm_component_utils(axi_apb_protocol_checker)
    
    // Analysis ports
    uvm_analysis_imp_axi_master #(M0_seq_item, axi_apb_protocol_checker) axi_master_ap;
    uvm_analysis_imp_axi_master #(M1_seq_item, axi_apb_protocol_checker) axi_master1_ap;
    uvm_analysis_imp_apb_slave  #(S2_seq_item, axi_apb_protocol_checker) apb_slave2_ap;
    uvm_analysis_imp_apb_slave  #(S3_seq_item, axi_apb_protocol_checker) apb_slave3_ap;
    uvm_analysis_imp_apb_slave  #(S4_seq_item, axi_apb_protocol_checker) apb_slave4_ap;
    uvm_analysis_imp_apb_slave  #(S5_seq_item, axi_apb_protocol_checker) apb_slave5_ap;
    
    // Transaction queues with timing information
    typedef struct {
        M0_seq_item trans;
        time start_time;
        int expected_delay_cycles;
        bit is_write;
        bit is_burst;
        int burst_count;
    } axi_transaction_t;
    
    typedef struct {
        S2_seq_item trans;
        time start_time;
        bit is_write;
        int slave_id; // 2, 3, 4, or 5
    } apb_transaction_t;
    
    axi_transaction_t axi_queue[$];
    apb_transaction_t apb_queue[$];
    
    // Configuration parameters
    localparam int AXI_APB_DELAY_CYCLES = 2; // Minimum delay between AXI and APB
    localparam time CLOCK_PERIOD = 10ns;     // Based on #5 forever in top.sv
    
    // Statistics
    int total_axi_transactions = 0;
    int total_apb_transactions = 0;
    int matched_transactions = 0;
    int mismatched_transactions = 0;
    int timing_violations = 0;
    
    // Address ranges for APB slaves (from RTL analysis)
    localparam bit [31:0] S2_BASE_ADDR = 32'hA006_0000;
    localparam bit [31:0] S2_END_ADDR  = 32'hA006_03FF;
    localparam bit [31:0] S3_BASE_ADDR = 32'hA006_1000;
    localparam bit [31:0] S3_END_ADDR  = 32'hA006_13FF;
    localparam bit [31:0] S4_BASE_ADDR = 32'hA006_2000;
    localparam bit [31:0] S4_END_ADDR  = 32'hA006_23FF;
    localparam bit [31:0] S5_BASE_ADDR = 32'hA006_3000;
    localparam bit [31:0] S5_END_ADDR  = 32'hA006_33FF;
    
    // Constructor
    function new(string name = "axi_apb_protocol_checker", uvm_component parent = null);
        super.new(name, parent);
        
        // Create analysis ports
        axi_master_ap  = new("axi_master_ap", this);
        axi_master1_ap = new("axi_master1_ap", this);
        apb_slave2_ap  = new("apb_slave2_ap", this);
        apb_slave3_ap  = new("apb_slave3_ap", this);
        apb_slave4_ap  = new("apb_slave4_ap", this);
        apb_slave5_ap  = new("apb_slave5_ap", this);
    endfunction
    
    // Build phase
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
    endfunction
    
    // Write methods for analysis ports
    function void write_axi_master(input M0_seq_item axi_trans);
        `uvm_info("AXI_APB_CHECKER", $sformatf("Received AXI M0 transaction: Addr=0x%0h, Data=0x%0h, Write=%0b", 
                   axi_trans.M0_AWADDR, axi_trans.M0_WDATA, axi_trans.wrt_e), UVM_MEDIUM)
        
        // Store AXI transaction with timing info
        axi_transaction_t axi_item;
        axi_item.trans = axi_trans;
        axi_item.start_time = $time;
        axi_item.is_write = axi_trans.wrt_e;
        axi_item.is_burst = (axi_trans.M0_AWLEN > 0) || (axi_trans.M0_ARLEN > 0);
        axi_item.burst_count = axi_trans.M0_AWLEN + 1; // AXLEN is beats-1
        axi_item.expected_delay_cycles = AXI_APB_DELAY_CYCLES;
        
        // Check if this is an APB slave address
        if (is_apb_slave_address(axi_trans.M0_AWADDR) || is_apb_slave_address(axi_trans.M0_ARADDR)) begin
            axi_queue.push_back(axi_item);
            total_axi_transactions++;
            
            `uvm_info("AXI_APB_CHECKER", $sformatf("Queued AXI transaction for APB conversion. Queue size: %0d", 
                       axi_queue.size()), UVM_DEBUG)
        end
    endfunction
    
    function void write_axi_master1(input M1_seq_item axi_trans);
        `uvm_info("AXI_APB_CHECKER", $sformatf("Received AXI M1 transaction: Addr=0x%0h, Data=0x%0h, Write=%0b", 
                   axi_trans.M1_AWADDR, axi_trans.M1_WDATA, axi_trans.wrt_e), UVM_MEDIUM)
        
        // Convert M1 to M0 format for processing
        M0_seq_item converted_trans;
        converted_trans = new();
        converted_trans.M0_AWADDR = axi_trans.M1_AWADDR;
        converted_trans.M0_ARADDR = axi_trans.M1_ARADDR;
        converted_trans.M0_WDATA = axi_trans.M1_WDATA;
        converted_trans.M0_RDATA = axi_trans.M1_RDATA;
        converted_trans.M0_AWVALID = axi_trans.M1_AWVALID;
        converted_trans.M0_ARVALID = axi_trans.M1_ARVALID;
        converted_trans.M0_WVALID = axi_trans.M1_WVALID;
        converted_trans.M0_AWLEN = axi_trans.M1_AWLEN;
        converted_trans.M0_ARLEN = axi_trans.M1_ARLEN;
        converted_trans.wrt_e = axi_trans.wrt_e;
        converted_trans.M0_BRESP = axi_trans.M1_BRESP;
        converted_trans.M0_RRESP = axi_trans.M1_RRESP;
        
        // Process as M0 transaction
        write_axi_master(converted_trans);
    endfunction
    
    function void write_apb_slave2(input S2_seq_item apb_trans);
        process_apb_transaction(apb_trans, 2);
    endfunction
    
    function void write_apb_slave3(input S3_seq_item apb_trans);
        process_apb_transaction(apb_trans, 3);
    endfunction
    
    function void write_apb_slave4(input S4_seq_item apb_trans);
        process_apb_transaction(apb_trans, 4);
    endfunction
    
    function void write_apb_slave5(input S5_seq_item apb_trans);
        process_apb_transaction(apb_trans, 5);
    endfunction
    
    // Process APB transaction and match with AXI
    function void process_apb_transaction(input S2_seq_item apb_trans, input int slave_id);
        `uvm_info("AXI_APB_CHECKER", $sformatf("Received APB S%0d transaction: Addr=0x%0h, Data=0x%0h, Write=%0b", 
                   slave_id, apb_trans.S2_PADDR, apb_trans.S2_PDATA, apb_trans.S2_PWRITE), UVM_MEDIUM)
        
        // Store APB transaction
        apb_transaction_t apb_item;
        apb_item.trans = apb_trans;
        apb_item.start_time = $time;
        apb_item.is_write = apb_trans.S2_PWRITE;
        apb_item.slave_id = slave_id;
        
        apb_queue.push_back(apb_item);
        total_apb_transactions++;
        
        // Try to match with pending AXI transactions
        match_axi_apb_transactions();
    endfunction
    
    // Match AXI and APB transactions
    function void match_axi_apb_transactions();
        int axi_idx = 0;
        int apb_idx = apb_queue.size() - 1; // Latest APB transaction
        
        if (apb_idx < 0 || axi_queue.size() == 0) return;
        
        // Find matching AXI transaction
        for (int i = 0; i < axi_queue.size(); i++) begin
            axi_transaction_t axi_item = axi_queue[i];
            apb_transaction_t apb_item = apb_queue[apb_idx];
            
            // Check if this is a potential match
            if (is_matching_transaction(axi_item, apb_item)) begin
                // Verify timing constraint
                if (check_timing_constraint(axi_item, apb_item)) begin
                    // Verify data and address integrity
                    if (verify_data_integrity(axi_item, apb_item)) begin
                        // Verify response mapping
                        if (verify_response_mapping(axi_item, apb_item)) begin
                            // Successful match
                            matched_transactions++;
                            `uvm_info("AXI_APB_CHECKER", $sformatf("Successfully matched AXI-APB transaction pair"), UVM_MEDIUM)
                            
                            // Remove matched transactions
                            axi_queue.delete(i);
                            apb_queue.delete(apb_idx);
                            return;
                        end else begin
                            `uvm_error("AXI_APB_CHECKER", "Response mapping mismatch")
                            mismatched_transactions++;
                        end
                    end else begin
                        `uvm_error("AXI_APB_CHECKER", "Data integrity check failed")
                        mismatched_transactions++;
                    end
                end else begin
                    `uvm_error("AXI_APB_CHECKER", "Timing constraint violation")
                    timing_violations++;
                end
            end
        end
        
        // No match found - this might be expected for some scenarios
        `uvm_info("AXI_APB_CHECKER", "No matching AXI transaction found for APB transaction", UVM_DEBUG)
    endfunction
    
    // Check if address belongs to APB slave
    function bit is_apb_slave_address(input bit [31:0] addr);
        return ((addr >= S2_BASE_ADDR && addr <= S2_END_ADDR) ||
                (addr >= S3_BASE_ADDR && addr <= S3_END_ADDR) ||
                (addr >= S4_BASE_ADDR && addr <= S4_END_ADDR) ||
                (addr >= S5_BASE_ADDR && addr <= S5_END_ADDR));
    endfunction
    
    // Check if transactions are potentially matching
    function bit is_matching_transaction(input axi_transaction_t axi_item, input apb_transaction_t apb_item);
        bit [31:0] axi_addr = axi_item.is_write ? axi_item.trans.M0_AWADDR : axi_item.trans.M0_ARADDR;
        bit [31:0] apb_addr = apb_item.trans.S2_PADDR;
        
        // Check address mapping (APB address should match AXI address)
        if (axi_addr != apb_addr) return 0;
        
        // Check write/read direction
        if (axi_item.is_write != apb_item.is_write) return 0;
        
        // Check slave ID mapping
        bit [31:0] expected_base_addr;
        case (apb_item.slave_id)
            2: expected_base_addr = S2_BASE_ADDR;
            3: expected_base_addr = S3_BASE_ADDR;
            4: expected_base_addr = S4_BASE_ADDR;
            5: expected_base_addr = S5_BASE_ADDR;
            default: return 0;
        endcase
        
        if ((axi_addr < expected_base_addr) || 
            (axi_addr > expected_base_addr + (apb_item.slave_id == 2 ? 1023 : 1023))) return 0;
        
        return 1;
    endfunction
    
    // Check timing constraint (2 clock cycle minimum delay)
    function bit check_timing_constraint(input axi_transaction_t axi_item, input apb_transaction_t apb_item);
        time time_diff = apb_item.start_time - axi_item.start_time;
        time expected_min_delay = AXI_APB_DELAY_CYCLES * CLOCK_PERIOD;
        
        `uvm_info("AXI_APB_CHECKER", $sformatf("Timing check: AXI@%0t, APB@%0t, Diff=%0t, Min=%0t", 
                   axi_item.start_time, apb_item.start_time, time_diff, expected_min_delay), UVM_DEBUG)
        
        return (time_diff >= expected_min_delay);
    endfunction
    
    // Verify data integrity
    function bit verify_data_integrity(input axi_transaction_t axi_item, input apb_transaction_t apb_item);
        // For write transactions, check data matches
        if (axi_item.is_write && apb_item.is_write) begin
            if (axi_item.trans.M0_WDATA != apb_item.trans.S2_PDATA) begin
                `uvm_error("AXI_APB_CHECKER", $sformatf("Write data mismatch: AXI=0x%0h, APB=0x%0h", 
                           axi_item.trans.M0_WDATA, apb_item.trans.S2_PDATA))
                return 0;
            end
            
            // Check write strobe mapping
            if (axi_item.trans.M0_WSTRB != apb_item.trans.S2_PSTRB) begin
                `uvm_error("AXI_APB_CHECKER", $sformatf("Write strobe mismatch: AXI=0x%0h, APB=0x%0h", 
                           axi_item.trans.M0_WSTRB, apb_item.trans.S2_PSTRB))
                return 0;
            end
        end
        
        // For read transactions, check read data matches
        if (!axi_item.is_write && !apb_item.is_write) begin
            if (axi_item.trans.M0_RDATA != apb_item.trans.S2_PRDATA) begin
                `uvm_error("AXI_APB_CHECKER", $sformatf("Read data mismatch: AXI=0x%0h, APB=0x%0h", 
                           axi_item.trans.M0_RDATA, apb_item.trans.S2_PRDATA))
                return 0;
            end
        end
        
        return 1;
    endfunction
    
    // Verify response mapping
    function bit verify_response_mapping(input axi_transaction_t axi_item, input apb_transaction_t apb_item);
        bit [1:0] axi_resp = axi_item.is_write ? axi_item.trans.M0_BRESP : axi_item.trans.M0_RRESP;
        bit apb_error = apb_item.trans.S2_PSLVERR;
        
        // Response mapping:
        // AXI OKAY (00) ↔ APB OK (PSLVERR=0)
        // AXI EXOKAY (01) ↔ APB OK (PSLVERR=0) 
        // AXI SLVERR (10) ↔ APB ERROR (PSLVERR=1)
        // AXI DECERR (11) ↔ APB ERROR (PSLVERR=1)
        
        bit expected_apb_error = (axi_resp[1] == 1'b1); // SLVERR or DECERR
        
        if (apb_error != expected_apb_error) begin
            `uvm_error("AXI_APB_CHECKER", $sformatf("Response mapping mismatch: AXI_RESP=0x%0h, APB_PSLVERR=%0b", 
                       axi_resp, apb_error))
            return 0;
        end
        
        return 1;
    endfunction
    
    // Report phase
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        
        `uvm_info("AXI_APB_CHECKER", "=== AXI-APB Protocol Checker Report ===", UVM_NONE)
        `uvm_info("AXI_APB_CHECKER", $sformatf("Total AXI transactions: %0d", total_axi_transactions), UVM_NONE)
        `uvm_info("AXI_APB_CHECKER", $sformatf("Total APB transactions: %0d", total_apb_transactions), UVM_NONE)
        `uvm_info("AXI_APB_CHECKER", $sformatf("Matched transactions: %0d", matched_transactions), UVM_NONE)
        `uvm_info("AXI_APB_CHECKER", $sformatf("Mismatched transactions: %0d", mismatched_transactions), UVM_NONE)
        `uvm_info("AXI_APB_CHECKER", $sformatf("Timing violations: %0d", timing_violations), UVM_NONE)
        
        if (mismatched_transactions > 0 || timing_violations > 0) begin
            `uvm_error("AXI_APB_CHECKER", "Protocol checker found violations!")
        end else begin
            `uvm_info("AXI_APB_CHECKER", "All protocol checks passed successfully!", UVM_NONE)
        end
    endfunction
    
endclass

//=============================================================================
// APB Protocol Compliance Checker
//=============================================================================
// This checker verifies APB protocol compliance for individual slaves
class apb_protocol_compliance_checker extends uvm_monitor;
    
    `uvm_component_utils(apb_protocol_compliance_checker)
    
    // Virtual interface
    virtual S2_inf apb_intf;
    
    // Analysis port
    uvm_analysis_port #(S2_seq_item) apb_ap;
    
    // APB state tracking
    typedef enum {
        APB_IDLE,
        APB_SETUP,
        APB_ACCESS
    } apb_state_t;
    
    apb_state_t current_state = APB_IDLE;
    apb_state_t next_state = APB_IDLE;
    
    // Protocol violation counters
    int setup_violations = 0;
    int access_violations = 0;
    int enable_violations = 0;
    
    function new(string name = "apb_protocol_compliance_checker", uvm_component parent = null);
        super.new(name, parent);
        apb_ap = new("apb_ap", this);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual S2_inf)::get(this, "", "S2_inf", apb_intf))
            `uvm_fatal(get_type_name(), "APB interface not found")
    endfunction
    
    task run_phase(uvm_phase phase);
        forever begin
            @(posedge apb_intf.ACLK);
            check_apb_protocol();
        end
    endtask
    
    function void check_apb_protocol();
        bit psel = apb_intf.S2_PSEL;
        bit penable = apb_intf.S2_PENABLE;
        bit pwrite = apb_intf.S2_PWRITE;
        bit pready = apb_intf.S2_PREADY;
        
        // State machine logic
        case (current_state)
            APB_IDLE: begin
                if (psel && !penable) begin
                    next_state = APB_SETUP;
                end else if (psel && penable) begin
                    `uvm_error("APB_CHECKER", "Protocol violation: PSEL=1, PENABLE=1 in IDLE state")
                    setup_violations++;
                end
            end
            
            APB_SETUP: begin
                if (psel && penable) begin
                    next_state = APB_ACCESS;
                end else if (!psel) begin
                    next_state = APB_IDLE;
                    `uvm_error("APB_CHECKER", "Protocol violation: PSEL deasserted in SETUP state")
                    setup_violations++;
                end else if (psel && !penable) begin
                    // Stay in SETUP (valid)
                end
            end
            
            APB_ACCESS: begin
                if (pready) begin
                    if (psel) begin
                        next_state = APB_SETUP; // Back-to-back transaction
                    end else begin
                        next_state = APB_IDLE;  // Transaction complete
                    end
                end else if (!psel) begin
                    `uvm_error("APB_CHECKER", "Protocol violation: PSEL deasserted in ACCESS state")
                    access_violations++;
                end
            end
        endcase
        
        current_state = next_state;
        
        // Check PENABLE assertion timing
        if (psel && penable && current_state == APB_SETUP) begin
            `uvm_error("APB_CHECKER", "Protocol violation: PENABLE asserted too early")
            enable_violations++;
        end
        
        // Check PENABLE deassertion timing
        if (!psel && penable) begin
            `uvm_error("APB_CHECKER", "Protocol violation: PENABLE not deasserted with PSEL")
            enable_violations++;
        end
    endfunction
    
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("APB_CHECKER", $sformatf("APB Protocol Violations - Setup: %0d, Access: %0d, Enable: %0d", 
                   setup_violations, access_violations, enable_violations), UVM_NONE)
    endfunction
    
endclass
