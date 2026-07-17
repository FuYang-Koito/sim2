interface Signal #(type Data_t);
    Data_t data;

    modport slave(
        input data
    );

    modport master(
        output data
    );
endinterface
