interface Stream #(type Data_t);
    logic valid;
    Data_t data;

    modport slave(
        input valid,
        input data
    );

    modport master(
        output valid,
        output data
    );
endinterface
