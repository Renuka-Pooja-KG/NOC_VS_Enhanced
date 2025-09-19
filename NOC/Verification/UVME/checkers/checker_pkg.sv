// Checker Package
// Package containing all checker classes for NOC arbiter verification

package checker_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    
    // Include all checker classes
    `include "axi4_protocol_checker.sv"
    `include "apb_protocol_checker.sv"
    `include "address_decoder_checker.sv"
    `include "data_integrity_checker.sv"
    `include "performance_checker.sv"
    
endpackage
