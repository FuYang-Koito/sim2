# Stream Editor RTL hierarchy

* str_edt_wrapper.v
    * async_fifo.v
    * ahb2cfg.v
    * str_edt_top.v
        * cfg_reg.v
        * stream_in_ctrl.v
        * stream_out_ctrl.v
        * instruction_ctrl.v
        * compute.v
        * out_buf_shuffle.v
