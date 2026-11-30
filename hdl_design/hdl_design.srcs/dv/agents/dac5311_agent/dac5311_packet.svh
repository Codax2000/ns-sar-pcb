// One decoded DAC5311 frame.
typedef enum int {
    DACP = 0,
    DACN = 1
} dac5311_channel_e;

class dac5311_packet extends uvm_sequence_item;

    // DACP or DACN.
    dac5311_channel_e channel;

    // Integer sample, 0 to 255. Power-down 01 is -1 and 10 is -2.
    int value;

    `uvm_object_utils_begin(dac5311_packet)
        `uvm_field_enum(dac5311_channel_e, channel, UVM_DEFAULT)
        `uvm_field_int(value, UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "dac5311_packet");
        super.new(name);
    endfunction

endclass
