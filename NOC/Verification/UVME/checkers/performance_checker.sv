// Performance Checker
// Comprehensive performance monitoring for NOC arbiter

class performance_checker extends uvm_component;
    `uvm_component_utils(performance_checker)
    
    // Analysis ports for monitoring all interfaces
    uvm_analysis_imp_m0 #(M0_seq_item, performance_checker) m0_ap;
    uvm_analysis_imp_m1 #(M1_seq_item, performance_checker) m1_ap;
    uvm_analysis_imp_s0 #(S0_seq_item, performance_checker) s0_ap;
    uvm_analysis_imp_s1 #(S1_seq_item, performance_checker) s1_ap;
    uvm_analysis_imp_s2 #(S2_seq_item, performance_checker) s2_ap;
    uvm_analysis_imp_s3 #(S3_seq_item, performance_checker) s3_ap;
    uvm_analysis_imp_s4 #(S4_seq_item, performance_checker) s4_ap;
    uvm_analysis_imp_s5 #(S5_seq_item, performance_checker) s5_ap;
    
    // Performance metrics
    typedef struct {
        time start_time;
        time end_time;
        int latency_cycles;
        int throughput_bytes;
        int master_id;
        int slave_id;
        int transaction_type; // 0=write, 1=read
        int burst_length;
        int data_size;
    } performance_metric_t;
    
    performance_metric_t performance_queue[$];
    
    // Statistics
    int total_transactions = 0;
    int total_write_transactions = 0;
    int total_read_transactions = 0;
    int total_burst_transactions = 0;
    int total_single_transactions = 0;
    
    // Latency statistics
    real avg_write_latency = 0;
    real avg_read_latency = 0;
    real avg_burst_latency = 0;
    real avg_single_latency = 0;
    int max_write_latency = 0;
    int max_read_latency = 0;
    int min_write_latency = 999999;
    int min_read_latency = 999999;
    
    // Throughput statistics
    real avg_throughput = 0;
    real max_throughput = 0;
    real min_throughput = 999999;
    int total_bytes_transferred = 0;
    
    // Arbitration statistics
    int m0_grants = 0;
    int m1_grants = 0;
    int s0_grants = 0;
    int s1_grants = 0;
    int s2_grants = 0;
    int s3_grants = 0;
    int s4_grants = 0;
    int s5_grants = 0;
    
    // Error counters
    int latency_violations = 0;
    int throughput_violations = 0;
    int arbitration_fairness_violations = 0;
    int deadlock_detections = 0;
    
    // Performance thresholds
    int max_acceptable_latency = 100; // cycles
    int min_acceptable_throughput = 100; // bytes/cycle
    int max_arbitration_imbalance = 10; // percentage
    
    // Coverage groups
    covergroup performance_cg;
        latency_range: coverpoint latency_cycles {
            bins very_fast = {[1:5]};
            bins fast = {[6:10]};
            bins medium = {[11:20]};
            bins slow = {[21:50]};
            bins very_slow = {[51:100]};
            bins unacceptable = {[101:$]};
        }
        throughput_range: coverpoint throughput_bytes {
            bins very_low = {[1:10]};
            bins low = {[11:50]};
            bins medium = {[51:100]};
            bins high = {[101:200]};
            bins very_high = {[201:$]};
        }
        burst_length: coverpoint burst_length {
            bins single = {1};
            bins burst_4 = {4};
            bins burst_8 = {8};
            bins burst_16 = {16};
        }
        master_slave_pair: coverpoint master_slave_pair {
            bins m0_s0 = {0};
            bins m0_s1 = {1};
            bins m0_s2 = {2};
            bins m0_s3 = {3};
            bins m0_s4 = {4};
            bins m0_s5 = {5};
            bins m1_s0 = {10};
            bins m1_s1 = {11};
            bins m1_s2 = {12};
            bins m1_s3 = {13};
            bins m1_s4 = {14};
            bins m1_s5 = {15};
        }
        transaction_type: coverpoint transaction_type {
            bins write = {0};
            bins read = {1};
        }
        
        // Cross coverage
        latency_x_burst: cross latency_range, burst_length;
        throughput_x_master_slave: cross throughput_range, master_slave_pair;
        latency_x_transaction_type: cross latency_range, transaction_type;
    endgroup
    
    function new(string name = "performance_checker", uvm_component parent = null);
        super.new(name, parent);
        m0_ap = new("m0_ap", this);
        m1_ap = new("m1_ap", this);
        s0_ap = new("s0_ap", this);
        s1_ap = new("s1_ap", this);
        s2_ap = new("s2_ap", this);
        s3_ap = new("s3_ap", this);
        s4_ap = new("s4_ap", this);
        s5_ap = new("s5_ap", this);
        performance_cg = new();
    endfunction
    
    // Calculate latency
    function int calculate_latency(time start_time, time end_time);
        return (end_time - start_time) / 10; // Assuming 10ns clock period
    endfunction
    
    // Calculate throughput
    function int calculate_throughput(int bytes_transferred, int latency_cycles);
        if (latency_cycles > 0) begin
            return bytes_transferred / latency_cycles;
        end else begin
            return 0;
        end
    endfunction
    
    // Record write transaction performance
    function void record_write_performance(int master_id, int slave_id, int burst_length, 
                                          int data_size, time start_time, time end_time);
        performance_metric_t metric;
        metric.start_time = start_time;
        metric.end_time = end_time;
        metric.latency_cycles = calculate_latency(start_time, end_time);
        metric.throughput_bytes = calculate_throughput(data_size, metric.latency_cycles);
        metric.master_id = master_id;
        metric.slave_id = slave_id;
        metric.transaction_type = 0; // write
        metric.burst_length = burst_length;
        metric.data_size = data_size;
        
        performance_queue.push_back(metric);
        update_statistics(metric);
        
        // Check performance thresholds
        check_latency_threshold(metric.latency_cycles, master_id, slave_id);
        check_throughput_threshold(metric.throughput_bytes, master_id, slave_id);
        
        // Update coverage
        this.latency_cycles = metric.latency_cycles;
        this.throughput_bytes = metric.throughput_bytes;
        this.burst_length = burst_length;
        this.master_slave_pair = master_id * 10 + slave_id;
        this.transaction_type = 0;
        performance_cg.sample();
    endfunction
    
    // Record read transaction performance
    function void record_read_performance(int master_id, int slave_id, int burst_length, 
                                         int data_size, time start_time, time end_time);
        performance_metric_t metric;
        metric.start_time = start_time;
        metric.end_time = end_time;
        metric.latency_cycles = calculate_latency(start_time, end_time);
        metric.throughput_bytes = calculate_throughput(data_size, metric.latency_cycles);
        metric.master_id = master_id;
        metric.slave_id = slave_id;
        metric.transaction_type = 1; // read
        metric.burst_length = burst_length;
        metric.data_size = data_size;
        
        performance_queue.push_back(metric);
        update_statistics(metric);
        
        // Check performance thresholds
        check_latency_threshold(metric.latency_cycles, master_id, slave_id);
        check_throughput_threshold(metric.throughput_bytes, master_id, slave_id);
        
        // Update coverage
        this.latency_cycles = metric.latency_cycles;
        this.throughput_bytes = metric.throughput_bytes;
        this.burst_length = burst_length;
        this.master_slave_pair = master_id * 10 + slave_id;
        this.transaction_type = 1;
        performance_cg.sample();
    endfunction
    
    // Update statistics
    function void update_statistics(performance_metric_t metric);
        total_transactions++;
        total_bytes_transferred += metric.data_size;
        
        if (metric.transaction_type == 0) begin
            total_write_transactions++;
            update_write_latency_stats(metric.latency_cycles);
        end else begin
            total_read_transactions++;
            update_read_latency_stats(metric.latency_cycles);
        end
        
        if (metric.burst_length > 1) begin
            total_burst_transactions++;
            update_burst_latency_stats(metric.latency_cycles);
        end else begin
            total_single_transactions++;
            update_single_latency_stats(metric.latency_cycles);
        end
        
        update_throughput_stats(metric.throughput_bytes);
        update_arbitration_stats(metric.master_id, metric.slave_id);
    endfunction
    
    // Update write latency statistics
    function void update_write_latency_stats(int latency);
        if (latency > max_write_latency) max_write_latency = latency;
        if (latency < min_write_latency) min_write_latency = latency;
        avg_write_latency = (avg_write_latency * (total_write_transactions - 1) + latency) / total_write_transactions;
    endfunction
    
    // Update read latency statistics
    function void update_read_latency_stats(int latency);
        if (latency > max_read_latency) max_read_latency = latency;
        if (latency < min_read_latency) min_read_latency = latency;
        avg_read_latency = (avg_read_latency * (total_read_transactions - 1) + latency) / total_read_transactions;
    endfunction
    
    // Update burst latency statistics
    function void update_burst_latency_stats(int latency);
        avg_burst_latency = (avg_burst_latency * (total_burst_transactions - 1) + latency) / total_burst_transactions;
    endfunction
    
    // Update single latency statistics
    function void update_single_latency_stats(int latency);
        avg_single_latency = (avg_single_latency * (total_single_transactions - 1) + latency) / total_single_transactions;
    endfunction
    
    // Update throughput statistics
    function void update_throughput_stats(int throughput);
        if (throughput > max_throughput) max_throughput = throughput;
        if (throughput < min_throughput) min_throughput = throughput;
        avg_throughput = (avg_throughput * (total_transactions - 1) + throughput) / total_transactions;
    endfunction
    
    // Update arbitration statistics
    function void update_arbitration_stats(int master_id, int slave_id);
        case (master_id)
            0: m0_grants++;
            1: m1_grants++;
        endcase
        
        case (slave_id)
            0: s0_grants++;
            1: s1_grants++;
            2: s2_grants++;
            3: s3_grants++;
            4: s4_grants++;
            5: s5_grants++;
        endcase
    endfunction
    
    // Check latency threshold
    function void check_latency_threshold(int latency, int master_id, int slave_id);
        if (latency > max_acceptable_latency) begin
            `uvm_error("PERFORMANCE", $sformatf("Latency violation: %0d cycles (max: %0d) for M%0d->S%0d", 
                      latency, max_acceptable_latency, master_id, slave_id))
            latency_violations++;
        end
    endfunction
    
    // Check throughput threshold
    function void check_throughput_threshold(int throughput, int master_id, int slave_id);
        if (throughput < min_acceptable_throughput) begin
            `uvm_error("PERFORMANCE", $sformatf("Throughput violation: %0d bytes/cycle (min: %0d) for M%0d->S%0d", 
                      throughput, min_acceptable_throughput, master_id, slave_id))
            throughput_violations++;
        end
    endfunction
    
    // Check arbitration fairness
    function void check_arbitration_fairness();
        int total_grants = m0_grants + m1_grants;
        if (total_grants > 0) begin
            real m0_percentage = (real'(m0_grants) / real'(total_grants)) * 100.0;
            real m1_percentage = (real'(m1_grants) / real'(total_grants)) * 100.0;
            
            if (m0_percentage - m1_percentage > max_arbitration_imbalance || 
                m1_percentage - m0_percentage > max_arbitration_imbalance) begin
                `uvm_warning("PERFORMANCE", $sformatf("Arbitration imbalance: M0=%0.1f%%, M1=%0.1f%%", 
                          m0_percentage, m1_percentage))
                arbitration_fairness_violations++;
            end
        end
    endfunction
    
    // Detect deadlocks
    function void detect_deadlocks();
        // Simple deadlock detection based on transaction timeouts
        foreach (performance_queue[i]) begin
            if (performance_queue[i].end_time == 0 && 
                ($time - performance_queue[i].start_time) > max_acceptable_latency * 10) begin
                `uvm_error("PERFORMANCE", "Potential deadlock detected")
                deadlock_detections++;
            end
        end
    endfunction
    
    // Analysis port implementations
    function void write_m0(M0_seq_item item);
        if (item.M0_AWVALID && item.M0_AWREADY) begin
            // Record write transaction start
        end
        if (item.M0_BVALID && item.M0_BREADY) begin
            // Record write transaction end
            record_write_performance(0, -1, item.M0_AWLEN + 1, (item.M0_AWLEN + 1) * 4, 
                                   item.M0_AWVALID, $time);
        end
        if (item.M0_ARVALID && item.M0_ARREADY) begin
            // Record read transaction start
        end
        if (item.M0_RVALID && item.M0_RREADY && item.M0_RLAST) begin
            // Record read transaction end
            record_read_performance(0, -1, item.M0_ARLEN + 1, (item.M0_ARLEN + 1) * 4, 
                                  item.M0_ARVALID, $time);
        end
    endfunction
    
    function void write_m1(M1_seq_item item);
        if (item.M1_AWVALID && item.M1_AWREADY) begin
            // Record write transaction start
        end
        if (item.M1_BVALID && item.M1_BREADY) begin
            // Record write transaction end
            record_write_performance(1, -1, item.M1_AWLEN + 1, (item.M1_AWLEN + 1) * 4, 
                                   item.M1_AWVALID, $time);
        end
        if (item.M1_ARVALID && item.M1_ARREADY) begin
            // Record read transaction start
        end
        if (item.M1_RVALID && item.M1_RREADY && item.M1_RLAST) begin
            // Record read transaction end
            record_read_performance(1, -1, item.M1_ARLEN + 1, (item.M1_ARLEN + 1) * 4, 
                                  item.M1_ARVALID, $time);
        end
    endfunction
    
    function void write_s0(S0_seq_item item);
        if (item.S0_AWVALID && item.S0_AWREADY) begin
            m0_grants++;
        end
        if (item.S0_ARVALID && item.S0_ARREADY) begin
            m0_grants++;
        end
    endfunction
    
    function void write_s1(S1_seq_item item);
        if (item.S1_AWVALID && item.S1_AWREADY) begin
            m1_grants++;
        end
        if (item.S1_ARVALID && item.S1_ARREADY) begin
            m1_grants++;
        end
    endfunction
    
    function void write_s2(S2_seq_item item);
        if (item.S2_PSEL && item.S2_PENABLE && item.S2_PREADY) begin
            s2_grants++;
        end
    endfunction
    
    function void write_s3(S3_seq_item item);
        if (item.S3_PSEL && item.S3_PENABLE && item.S3_PREADY) begin
            s3_grants++;
        end
    endfunction
    
    function void write_s4(S4_seq_item item);
        if (item.S4_PSEL && item.S4_PENABLE && item.S4_PREADY) begin
            s4_grants++;
        end
    endfunction
    
    function void write_s5(S5_seq_item item);
        if (item.S5_PSEL && item.S5_PENABLE && item.S5_PREADY) begin
            s5_grants++;
        end
    endfunction
    
    // Periodic performance monitoring
    task run_phase(uvm_phase phase);
        super.run_phase(phase);
        forever begin
            #10000; // Check every 10000ns
            check_arbitration_fairness();
            detect_deadlocks();
        end
    endtask
    
    // Report function
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("PERFORMANCE", $sformatf("Total Transactions: %0d", total_transactions), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Write Transactions: %0d", total_write_transactions), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Read Transactions: %0d", total_read_transactions), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Burst Transactions: %0d", total_burst_transactions), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Single Transactions: %0d", total_single_transactions), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Total Bytes Transferred: %0d", total_bytes_transferred), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Average Write Latency: %0.2f cycles", avg_write_latency), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Average Read Latency: %0.2f cycles", avg_read_latency), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Max Write Latency: %0d cycles", max_write_latency), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Max Read Latency: %0d cycles", max_read_latency), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Min Write Latency: %0d cycles", min_write_latency), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Min Read Latency: %0d cycles", min_read_latency), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Average Throughput: %0.2f bytes/cycle", avg_throughput), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Max Throughput: %0.2f bytes/cycle", max_throughput), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Min Throughput: %0.2f bytes/cycle", min_throughput), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("M0 Grants: %0d", m0_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("M1 Grants: %0d", m1_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("S0 Grants: %0d", s0_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("S1 Grants: %0d", s1_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("S2 Grants: %0d", s2_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("S3 Grants: %0d", s3_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("S4 Grants: %0d", s4_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("S5 Grants: %0d", s5_grants), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Latency Violations: %0d", latency_violations), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Throughput Violations: %0d", throughput_violations), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Arbitration Fairness Violations: %0d", arbitration_fairness_violations), UVM_MEDIUM)
        `uvm_info("PERFORMANCE", $sformatf("Deadlock Detections: %0d", deadlock_detections), UVM_MEDIUM)
    endfunction
    
    // Coverage variables
    int latency_cycles, throughput_bytes, burst_length, master_slave_pair, transaction_type;
    
endclass
