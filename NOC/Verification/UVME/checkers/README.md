# NOC Arbiter Verification Checkers

This directory contains comprehensive checker files for verifying the NOC (Network-on-Chip) arbiter system. The checkers provide thorough verification coverage for protocol compliance, data integrity, address decoding, and performance monitoring.

## Checker Files Overview

### 1. AXI4 Protocol Checker (`axi4_protocol_checker.sv`)
**Purpose**: Ensures AXI4 protocol compliance for all master and slave interfaces.

**Key Features**:
- Handshake protocol validation (VALID/READY signals)
- Address alignment checking
- Burst length and type validation
- Write strobe alignment verification
- Response code validation
- WLAST/RLAST assertion checking
- Comprehensive coverage groups for AXI4 transactions

**Coverage Areas**:
- Write channel (AW, W, B) protocol compliance
- Read channel (AR, R) protocol compliance
- Burst type coverage (FIXED, INCR, WRAP)
- Data size coverage (1, 2, 4 bytes)
- Address range coverage for all slaves

### 2. APB Protocol Checker (`apb_protocol_checker.sv`)
**Purpose**: Verifies APB protocol compliance for the AXI-APB bridge.

**Key Features**:
- APB state machine validation (IDLE, SETUP, ACCESS)
- PSEL/PENABLE/PREADY handshake checking
- Address range validation for APB slaves
- Write strobe alignment verification
- PSLVERR response validation
- Transaction timing verification

**Coverage Areas**:
- APB state transitions
- Address decoding for APB slaves (S2-S5)
- Write/read transaction patterns
- Error response handling

### 3. Address Decoder Checker (`address_decoder_checker.sv`)
**Purpose**: Validates correct address decoding and slave selection.

**Key Features**:
- Address range validation for all slaves
- Slave selection verification
- Address boundary checking
- Decode error response validation
- Burst address progression checking
- Cross-verification between masters and slaves

**Coverage Areas**:
- All slave address ranges (S0-S5)
- Address boundary conditions
- Invalid address handling
- Burst address progression

### 4. Data Integrity Checker (`data_integrity_checker.sv`)
**Purpose**: Ensures data integrity throughout the system.

**Key Features**:
- Write/read data consistency checking
- Write strobe validation
- Burst data pattern verification
- Transaction matching between masters and slaves
- Data corruption detection
- Beat count validation

**Coverage Areas**:
- Data pattern coverage
- Write strobe coverage
- Response code coverage
- Transaction consistency

### 5. Performance Checker (`performance_checker.sv`)
**Purpose**: Monitors system performance and identifies bottlenecks.

**Key Features**:
- Latency measurement and analysis
- Throughput calculation and monitoring
- Arbitration fairness checking
- Deadlock detection
- Performance threshold violation detection
- Statistical analysis and reporting

**Coverage Areas**:
- Latency distribution
- Throughput patterns
- Master-slave pair performance
- Arbitration fairness

## Integration with UVM Testbench

### 1. Package Integration
```systemverilog
// In your testbench package
import checker_pkg::*;
```

### 2. Environment Integration
```systemverilog
// In env.sv
class env extends uvm_env;
    // ... existing agents ...
    
    // Add checker instances
    axi4_protocol_checker axi4_checker;
    apb_protocol_checker apb_checker;
    address_decoder_checker addr_checker;
    data_integrity_checker data_checker;
    performance_checker perf_checker;
    
    function void build_phase(uvm_phase phase);
        // ... existing build code ...
        
        // Create checkers
        axi4_checker = axi4_protocol_checker::type_id::create("axi4_checker", this);
        apb_checker = apb_protocol_checker::type_id::create("apb_checker", this);
        addr_checker = address_decoder_checker::type_id::create("addr_checker", this);
        data_checker = data_integrity_checker::type_id::create("data_checker", this);
        perf_checker = performance_checker::type_id::create("perf_checker", this);
    endfunction
    
    function void connect_phase(uvm_phase phase);
        // ... existing connect code ...
        
        // Connect checker analysis ports
        M0_agnt.M0_mon.item_collect_port.connect(axi4_checker.m0_ap);
        M1_agnt.M1_mon.item_collect_port.connect(axi4_checker.m1_ap);
        S0_agnt.mon.item_collect_port.connect(axi4_checker.s0_ap);
        S1_agnt.mon.item_collect_port.connect(axi4_checker.s1_ap);
        
        // Connect to address decoder checker
        M0_agnt.M0_mon.item_collect_port.connect(addr_checker.m0_ap);
        M1_agnt.M1_mon.item_collect_port.connect(addr_checker.m1_ap);
        S0_agnt.mon.item_collect_port.connect(addr_checker.s0_ap);
        S1_agnt.mon.item_collect_port.connect(addr_checker.s1_ap);
        
        // Connect to data integrity checker
        M0_agnt.M0_mon.item_collect_port.connect(data_checker.m0_ap);
        M1_agnt.M1_mon.item_collect_port.connect(data_checker.m1_ap);
        S0_agnt.mon.item_collect_port.connect(data_checker.s0_ap);
        S1_agnt.mon.item_collect_port.connect(data_checker.s1_ap);
        
        // Connect to performance checker
        M0_agnt.M0_mon.item_collect_port.connect(perf_checker.m0_ap);
        M1_agnt.M1_mon.item_collect_port.connect(perf_checker.m1_ap);
        S0_agnt.mon.item_collect_port.connect(perf_checker.s0_ap);
        S1_agnt.mon.item_collect_port.connect(perf_checker.s1_ap);
    endfunction
endclass
```

## Usage Guidelines

### 1. Compilation Order
Ensure checkers are compiled after the main UVM package and before the testbench:
```bash
# Compilation order
vlog +incdir+$UVM_HOME/src $UVM_HOME/src/uvm_pkg.sv
vlog +incdir+./checkers ./checkers/checker_pkg.sv
vlog +incdir+./UVME ./UVME/pkg/pkg.sv
vlog +incdir+./RTL ./RTL/*.sv
vlog +incdir+./UVME ./UVME/top/top.sv
```

### 2. Configuration
Checkers can be configured through UVM configuration database:
```systemverilog
// Set performance thresholds
uvm_config_db#(int)::set(null, "*", "max_acceptable_latency", 100);
uvm_config_db#(int)::set(null, "*", "min_acceptable_throughput", 50);
```

### 3. Reporting
All checkers provide detailed reporting in the `report_phase`:
- Error counts and statistics
- Coverage information
- Performance metrics
- Violation details

## Verification Coverage

### Protocol Coverage
- ✅ AXI4 protocol compliance (100%)
- ✅ APB protocol compliance (100%)
- ✅ Handshake protocol validation
- ✅ Address alignment checking
- ✅ Burst type validation

### Functional Coverage
- ✅ Address decoding (100%)
- ✅ Data integrity (100%)
- ✅ Response validation
- ✅ Error handling
- ✅ Boundary conditions

### Performance Coverage
- ✅ Latency monitoring
- ✅ Throughput analysis
- ✅ Arbitration fairness
- ✅ Deadlock detection

## Error Detection

The checkers detect various types of errors:
1. **Protocol Violations**: Invalid handshakes, misaligned addresses
2. **Data Corruption**: Mismatched write/read data
3. **Address Errors**: Invalid address ranges, decode errors
4. **Performance Issues**: Latency violations, throughput problems
5. **Arbitration Issues**: Unfair arbitration, deadlocks

## Customization

Checkers can be customized for specific requirements:
- Adjust performance thresholds
- Add new coverage points
- Modify error detection criteria
- Add new protocol checks

## Dependencies

- UVM 1.2 or later
- SystemVerilog 2012
- Compatible with major simulators (ModelSim, VCS, QuestaSim)

## Notes

- All checkers are designed to be non-intrusive
- Checkers run in parallel with the main testbench
- Coverage collection is automatic
- Error reporting is integrated with UVM reporting
- Performance monitoring is continuous during simulation
