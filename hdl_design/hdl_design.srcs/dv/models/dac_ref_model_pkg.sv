// Bit-exact DAC sine datapath: phase accumulator, CORDIC, DSM, and offset-binary output.
package dac_ref_model_pkg;

    typedef enum int {
        DACP = 0,
        DACN = 1
    } dac_channel_e;

    // One channel's generation fields. mode is 0 for DC and 1 for AC.
    // frequency is the phase step in Q(16.16) turns. dc_value is an integer code.
    typedef struct {
        bit [3:0]  amplitude_div_linear;
        bit [3:0]  amplitude_div_log;
        bit [7:0]  dc_value;
        bit [15:0] frequency;
        bit [7:0]  clk_div_value;
        bit        enable;
        bit        mode;
        bit        dsm_enable;
    } dac_gen_param_t;

    localparam logic signed [15:0] CORDIC_ATAN [0:15] = '{
        16'sd8192, 16'sd4836, 16'sd2555, 16'sd1297,
        16'sd651,  16'sd326,  16'sd163,  16'sd81,
        16'sd41,   16'sd20,   16'sd10,   16'sd5,
        16'sd3,    16'sd1,    16'sd1,    16'sd0
    };

    // Shared phase, CORDIC, and delta-sigma state for DACP and DACN.
    class dac_ref_model;

        bit [3:0]  amplitude_div_linear = 4'd8;
        bit [3:0]  amplitude_div_log = 4'hF;
        bit [7:0]  dc_value [2];
        bit [15:0] frequency;
        bit [7:0]  clk_div_value;
        bit        channel_enable [2];
        bit        mode [2];
        bit        dsm_enable;

        local bit [15:0] phase;
        local logic signed [31:0] previous;
        local logic signed [31:0] older;
        local bit sample_ready;
        local bit dacp_read;
        local bit dacn_read;
        local bit [7:0] sample_dacp;
        local bit [7:0] sample_dacn;

        // channel selects DACP or DACN. param is that channel's generation fields.
        // frequency is the phase step in Q(16.16) turns. dc_value is the DC integer
        // value. amplitude_div_linear and amplitude_div_log are integer dividers.
        function void set_param(dac_channel_e channel, dac_gen_param_t param);
            int idx;
            idx = int'(channel);
            amplitude_div_linear = param.amplitude_div_linear;
            amplitude_div_log = param.amplitude_div_log;
            frequency = param.frequency;
            clk_div_value = param.clk_div_value;
            dsm_enable = param.dsm_enable;
            dc_value[idx] = param.dc_value;
            channel_enable[idx] = param.enable;
            mode[idx] = param.mode;
        endfunction

        // channel selects DACP or DACN. Returns the next DAC integer value, 0 to 255.
        function int get_next_value(dac_channel_e channel);
            bit is_dacp;
            is_dacp = (channel == DACP);
            if (!sample_ready || (is_dacp && dacp_read) || (!is_dacp && dacn_read)) begin
                step();
                sample_ready = 1;
                dacp_read = 0;
                dacn_read = 0;
            end
            if (is_dacp) begin
                dacp_read = 1;
                return int'(sample_dacp);
            end
            dacn_read = 1;
            return int'(sample_dacn);
        endfunction

        // channel selects DACP or DACN. Clears the shared phase and modulator state.
        function void get_reset(dac_channel_e channel);
            phase = '0;
            previous = '0;
            older = '0;
            sample_ready = 0;
            dacp_read = 0;
            dacn_read = 0;
        endfunction

        local function logic signed [15:0] sat16(input logic signed [31:0] value);
            if (value > 32'sd32767)
                return 16'sd32767;
            else if (value < -32'sd32768)
                return -16'sd32768;
            else
                return value[15:0];
        endfunction

        local function logic signed [15:0] scale_magnitude(input bit [3:0] scale);
            localparam logic signed [15:0] FULL_SCALE = 16'sh52E7;
            logic signed [31:0] sum;
            sum = '0;
            for (int bit_index = 0; bit_index < 4; bit_index++) begin
                if (scale[bit_index])
                    sum += 32'(FULL_SCALE) >>> (4 - bit_index);
            end
            return sat16(sum);
        endfunction

        // phase_q is the signed Q(16.16) phase. Returns the cosine mantissa in Q(1.15).
        local function logic signed [15:0] cordic_cosine(
            input bit [3:0] scale,
            input logic signed [15:0] phase_q
        );
            logic signed [15:0] magnitude;
            logic signed [15:0] x;
            logic signed [15:0] y;
            logic signed [15:0] z;
            magnitude = scale_magnitude(scale);
            case (phase_q[15:14])
                2'h0: begin
                    x = magnitude;
                    y = '0;
                end
                2'h1: begin
                    x = '0;
                    y = magnitude;
                end
                2'h2: begin
                    x = -magnitude;
                    y = '0;
                end
                default: begin
                    x = '0;
                    y = -magnitude;
                end
            endcase
            z = signed'({2'b00, phase_q[13:0]});
            for (int index = 0; index < 16; index++) begin
                logic signed [15:0] shifted_x;
                logic signed [15:0] shifted_y;
                shifted_x = x >>> index;
                shifted_y = y >>> index;
                if (z >= 0) begin
                    x = sat16(32'(x) - 32'(shifted_y));
                    y = sat16(32'(y) + 32'(shifted_x));
                    z = sat16(32'(z) - 32'(CORDIC_ATAN[index]));
                end
                else begin
                    x = sat16(32'(x) + 32'(shifted_y));
                    y = sat16(32'(y) - 32'(shifted_x));
                    z = sat16(32'(z) + 32'(CORDIC_ATAN[index]));
                end
            end
            return y;
        endfunction

        local function bit [7:0] offset_binary(input logic signed [7:0] code);
            return 8'(9'(code) + 9'sd128);
        endfunction

        local function logic signed [7:0] negate_code(input logic signed [7:0] code);
            if (code == -8'sd128)
                return 8'sd127;
            return -code;
        endfunction

        local function logic signed [7:0] modulate(input logic signed [15:0] sample);
            logic signed [31:0] acc;
            logic signed [31:0] quantized;
            logic signed [31:0] err;
            logic signed [7:0] code;
            logic signed [31:0] next_previous;
            acc = 32'(sample) + older + (previous <<< 1);
            quantized = acc >>> 8;
            if (quantized > 32'sd127)
                code = 8'sd127;
            else if (quantized < -32'sd128)
                code = -8'sd128;
            else
                code = quantized[7:0];
            err = (32'(code) <<< 8) - acc;
            next_previous = -err;
            older = -previous;
            previous = next_previous;
            return code;
        endfunction

        local function void step();
            logic signed [15:0] cosine;
            logic signed [7:0] code;
            cosine = cordic_cosine(amplitude_div_linear, signed'(phase));
            cosine = cosine >>> (15 - amplitude_div_log);
            if (dsm_enable)
                code = modulate(cosine);
            else
                code = 8'(cosine >>> 8);
            if (mode[DACP])
                sample_dacp = offset_binary(code);
            else
                sample_dacp = dc_value[DACP];
            if (mode[DACN])
                sample_dacn = offset_binary(negate_code(code));
            else
                sample_dacn = dc_value[DACN];
            phase = phase + frequency;
        endfunction

    endclass

endpackage
