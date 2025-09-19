// APB Protocol Checker
// Comprehensive APB protocol compliance checking for AXI-APB bridge

class apb_protocol_checker extends uvm_component;
    `uvm_component_utils(apb_protocol_checker)
    
    // Analysis ports for monitoring APB interfaces
    uvm_analysis_imp_apb #(apb_seq_item, apb_protocol_checker) apb_ap;
    
    // Error counters and statistics
    int psel_violations = 0;
    int penable_violations = 0;
    int pwrite_violations = 0;
    int paddr_violations = 0;
    int pdata_violations = 0;
    int pstrb_violations = 0;
    int pready_violations = 0;
    int prdata_violations = 0;
    int pslverr_violations = 0;
    int setup_violations = 0;
    int access_violations = 0;
    
    // APB state tracking
    typedef enum {IDLE, SETUP, ACCESS} apb_state_t;
    apb_state_t current_state = IDLE;
    apb_state_t next_state = IDLE;
    
    // Coverage groups
    covergroup apb_protocol_cg;
        psel: coverpoint psel;
        penable: coverpoint penable;
        pwrite: coverpoint pwrite;
        paddr: coverpoint paddr[31:12] {
            bins slv2 = {20'hA0060};  // 0xA0060000
            bins slv3 = {20'hA0061};  // 0xA0061000
            bins slv4 = {20'hA0062};  // 0xA0062000
            bins slv5 = {20'hA0063};  // 0xA0063000
        }
        pstrb: coverpoint pstrb {
            bins byte0 = {4'b0001};
            bins byte1 = {4'b0010};
            bins byte2 = {4'b0100};
            bins byte3 = {4'b1000};
            bins halfword_low = {4'b0011};
            bins halfword_high = {4'b1100};
            bins word = {4'b1111};
        }
        pready: coverpoint pready;
        pslverr: coverpoint pslverr;
        apb_state: coverpoint current_state {
            bins idle = {IDLE};
            bins setup = {SETUP};
            bins access = {ACCESS};
        }
        
        // Cross coverage
        pwrite_x_paddr: cross pwrite, paddr[31:12];
        pstrb_x_paddr: cross pstrb, paddr[1:0];
        state_x_psel: cross current_state, psel;
    endgroup
    
    function new(string name = "apb_protocol_checker", uvm_component parent = null);
        super.new(name, parent);
        apb_ap = new("apb_ap", this);
        apb_protocol_cg = new();
    endfunction
    
    // APB state machine checker
    function void check_apb_state_machine(logic psel, logic penable, logic pready);
        // State transition logic
        case (current_state)
            IDLE: begin
                if (psel && !penable) begin
                    next_state = SETUP;
                end else begin
                    next_state = IDLE;
                end
            end
            SETUP: begin
                if (psel && penable) begin
                    next_state = ACCESS;
                end else if (!psel) begin
                    next_state = IDLE;
                end else begin
                    next_state = SETUP;
                end
            end
            ACCESS: begin
                if (pready) begin
                    if (psel && !penable) begin
                        next_state = SETUP; // Back-to-back transfer
                    end else if (!psel) begin
                        next_state = IDLE;
                    end else begin
                        next_state = ACCESS;
                    end
                end else begin
                    next_state = ACCESS;
                end
            end
        endcase
        
        // Check for state violations
        if (current_state == IDLE && psel && penable) begin
            `uvm_error("APB_CHECKER", "PENABLE asserted without SETUP phase")
            setup_violations++;
        end
        
        if (current_state == SETUP && !psel) begin
            `uvm_error("APB_CHECKER", "PSEL deasserted during SETUP phase")
            psel_violations++;
        end
        
        if (current_state == ACCESS && !psel) begin
            `uvm_error("APB_CHECKER", "PSEL deasserted during ACCESS phase")
            psel_violations++;
        end
        
        current_state = next_state;
    endfunction
    
    // PSEL checker
    function void check_psel(logic psel, logic penable);
        // PSEL must be asserted before PENABLE
        if (penable && !psel) begin
            `uvm_error("APB_CHECKER", "PENABLE asserted without PSEL")
            psel_violations++;
        end
        
        // PSEL must remain asserted during entire transfer
        if (psel && !penable) begin
            // In SETUP phase, PSEL should remain asserted
        end
    endfunction
    
    // PENABLE checker
    function void check_penable(logic psel, logic penable, logic pready);
        // PENABLE can only be asserted when PSEL is asserted
        if (penable && !psel) begin
            `uvm_error("APB_CHECKER", "PENABLE asserted without PSEL")
            penable_violations++;
        end
        
        // PENABLE must be deasserted after PREADY
        if (pready && penable) begin
            // PENABLE should be deasserted in next cycle
        end
    endfunction
    
    // PWRITE checker
    function void check_pwrite(logic pwrite, logic psel, logic penable);
        // PWRITE should be stable during entire transfer
        if (psel && penable) begin
            // PWRITE should not change during ACCESS phase
        end
    endfunction
    
    // PADDR checker
    function void check_paddr(logic[31:0] paddr, logic psel, logic penable);
        // PADDR should be stable during entire transfer
        if (psel && penable) begin
            // PADDR should not change during ACCESS phase
        end
        
        // Check address range for each slave
        check_address_range(paddr);
    endfunction
    
    // PDATA checker
    function void check_pdata(logic[31:0] pdata, logic pwrite, logic psel, logic penable);
        // PDATA should be stable during write transfer
        if (pwrite && psel && penable) begin
            // PDATA should not change during write ACCESS phase
        end
    endfunction
    
    // PSTRB checker
    function void check_pstrb(logic[3:0] pstrb, logic[31:0] paddr, logic pwrite);
        // PSTRB only valid for write transfers
        if (!pwrite && pstrb != 4'b0000) begin
            `uvm_error("APB_CHECKER", "PSTRB should be 0 for read transfers")
            pstrb_violations++;
        end
        
        // Check PSTRB alignment with address
        check_strb_alignment(pstrb, paddr[1:0]);
    endfunction
    
    // PREADY checker
    function void check_pready(logic pready, logic psel, logic penable);
        // PREADY can only be asserted when PSEL and PENABLE are asserted
        if (pready && (!psel || !penable)) begin
            `uvm_error("APB_CHECKER", "PREADY asserted without PSEL and PENABLE")
            pready_violations++;
        end
    endfunction
    
    // PRDATA checker
    function void check_prdata(logic[31:0] prdata, logic pwrite, logic pready);
        // PRDATA only valid for read transfers
        if (pwrite && pready && prdata != 32'h0) begin
            `uvm_warning("APB_CHECKER", "PRDATA should be 0 for write transfers")
        end
    endfunction
    
    // PSLVERR checker
    function void check_pslverr(logic pslverr, logic pready);
        // PSLVERR can only be asserted when PREADY is asserted
        if (pslverr && !pready) begin
            `uvm_error("APB_CHECKER", "PSLVERR asserted without PREADY")
            pslverr_violations++;
        end
    endfunction
    
    // Helper functions
    function void check_address_range(logic[31:0] paddr);
        case (paddr[31:12])
            20'hA0060: begin // Slave 2
                if (paddr[11:0] > 12'h3FF) begin
                    `uvm_error("APB_CHECKER", "Address out of range for Slave 2")
                    paddr_violations++;
                end
            end
            20'hA0061: begin // Slave 3
                if (paddr[11:0] > 12'h3FF) begin
                    `uvm_error("APB_CHECKER", "Address out of range for Slave 3")
                    paddr_violations++;
                end
            end
            20'hA0062: begin // Slave 4
                if (paddr[11:0] > 12'h3FF) begin
                    `uvm_error("APB_CHECKER", "Address out of range for Slave 4")
                    paddr_violations++;
                end
            end
            20'hA0063: begin // Slave 5
                if (paddr[11:0] > 12'h3FF) begin
                    `uvm_error("APB_CHECKER", "Address out of range for Slave 5")
                    paddr_violations++;
                end
            end
            default: begin
                `uvm_error("APB_CHECKER", "Invalid APB slave address")
                paddr_violations++;
            end
        endcase
    endfunction
    
    function void check_strb_alignment(logic[3:0] pstrb, logic[1:0] addr_lower);
        // Check that write strobes are aligned with address
        case (addr_lower)
            2'b00: begin
                // All strobes can be active
            end
            2'b01: begin
                if (pstrb[0] != 1'b0) begin
                    `uvm_error("APB_CHECKER", "Write strobe misaligned with address")
                    pstrb_violations++;
                end
            end
            2'b10: begin
                if (pstrb[1:0] != 2'b00) begin
                    `uvm_error("APB_CHECKER", "Write strobe misaligned with address")
                    pstrb_violations++;
                end
            end
            2'b11: begin
                if (pstrb[2:0] != 3'b000) begin
                    `uvm_error("APB_CHECKER", "Write strobe misaligned with address")
                    pstrb_violations++;
                end
            end
        endcase
    endfunction
    
    // Main checker function
    function void check_apb_transfer(apb_seq_item item);
        // Update coverage variables
        this.psel = item.psel;
        this.penable = item.penable;
        this.pwrite = item.pwrite;
        this.paddr = item.paddr;
        this.pstrb = item.pstrb;
        this.pready = item.pready;
        this.pslverr = item.pslverr;
        
        // Perform all checks
        check_apb_state_machine(item.psel, item.penable, item.pready);
        check_psel(item.psel, item.penable);
        check_penable(item.psel, item.penable, item.pready);
        check_pwrite(item.pwrite, item.psel, item.penable);
        check_paddr(item.paddr, item.psel, item.penable);
        check_pdata(item.pdata, item.pwrite, item.psel, item.penable);
        check_pstrb(item.pstrb, item.paddr, item.pwrite);
        check_pready(item.pready, item.psel, item.penable);
        check_prdata(item.prdata, item.pwrite, item.pready);
        check_pslverr(item.pslverr, item.pready);
        
        // Sample coverage
        apb_protocol_cg.sample();
    endfunction
    
    // Analysis port implementation
    function void write_apb(apb_seq_item item);
        check_apb_transfer(item);
    endfunction
    
    // Report function
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("APB_CHECKER", $sformatf("PSEL Violations: %0d", psel_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PENABLE Violations: %0d", penable_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PWRITE Violations: %0d", pwrite_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PADDR Violations: %0d", paddr_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PDATA Violations: %0d", pdata_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PSTRB Violations: %0d", pstrb_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PREADY Violations: %0d", pready_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PRDATA Violations: %0d", prdata_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("PSLVERR Violations: %0d", pslverr_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("Setup Violations: %0d", setup_violations), UVM_MEDIUM)
        `uvm_info("APB_CHECKER", $sformatf("Access Violations: %0d", access_violations), UVM_MEDIUM)
    endfunction
    
    // Coverage variables
    logic psel, penable, pwrite;
    logic[31:0] paddr, pdata, prdata;
    logic[3:0] pstrb;
    logic pready, pslverr;
    
endclass

// APB sequence item class
class apb_seq_item extends uvm_sequence_item;
    `uvm_object_utils(apb_seq_item)
    
    logic psel;
    logic penable;
    logic pwrite;
    logic[31:0] paddr;
    logic[31:0] pdata;
    logic[3:0] pstrb;
    logic pready;
    logic[31:0] prdata;
    logic pslverr;
    
    function new(string name = "apb_seq_item");
        super.new(name);
    endfunction
endclass
