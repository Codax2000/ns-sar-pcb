// Compares dac_ref_model against dac_ref_vectors.txt from the Python model.
module dac_ref_model_sanity;
    import dac_ref_model_pkg::*;

    dac_ref_model model;
    int fd;
    int mismatches;
    int samples;
    string path;

    initial begin
        model = new();
        if (!$value$plusargs("vectors=%s", path))
            path = "dac_ref_vectors.txt";
        fd = $fopen(path, "r");
        if (fd == 0)
            $fatal(1, "could not open %s", path);

        mismatches = 0;
        samples = 0;
        while (!$feof(fd)) begin
            int linear, alog, frequency, dsm, pmode, nmode, pdc, ndc, count;
            int got;
            dac_gen_param_t param;
            got = $fscanf(fd, "%d %d %d %d %d %d %d %d %d",
                linear, alog, frequency, dsm, pmode, nmode, pdc, ndc, count);
            if (got != 9)
                break;
            param.amplitude_div_linear = linear[3:0];
            param.amplitude_div_log = alog[3:0];
            param.frequency = frequency[15:0];
            param.clk_div_value = '0;
            param.dsm_enable = dsm[0];
            param.enable = 1;
            param.mode = pmode[0];
            param.dc_value = pdc[7:0];
            model.set_param(DACP, param);
            param.mode = nmode[0];
            param.dc_value = ndc[7:0];
            model.set_param(DACN, param);
            model.get_reset(DACP);
            for (int index = 0; index < count; index++) begin
                int exp_p, exp_n, got_p, got_n;
                void'($fscanf(fd, "%d %d", exp_p, exp_n));
                got_p = model.get_next_value(DACP);
                got_n = model.get_next_value(DACN);
                samples++;
                if (got_p != exp_p || got_n != exp_n) begin
                    mismatches++;
                    $display("mismatch sample %0d: dacp %0d expected %0d, dacn %0d expected %0d",
                        index, got_p, exp_p, got_n, exp_n);
                end
            end
        end
        $fclose(fd);
        if (samples == 0)
            $fatal(1, "no vectors read from %s", path);
        if (mismatches != 0)
            $fatal(1, "%0d mismatches in %0d samples", mismatches, samples);
        $display("dac_ref_model matched %0d samples", samples);
        $finish;
    end
endmodule
