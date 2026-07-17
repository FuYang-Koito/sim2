# Genesys ZU-5EV Evaluation Kit with Sony IMX459

## create_project.tcl script

In the TCL console, use below command to create a base tcl script.
```
write_project_tcl -force ./create_project.tcl
```

The script tends to generate script which imports the source code into project folder, which will be hard to use during debug. Instead, we want to let Vivado project reference the source files, thus the Vivado project can get updated after we changed the source file itself.

The following modification needs to be performed before commiting to git:

- Remove any reference of the `*.dcp` files. We don't need to commit sythesis checkpoint to git.
- Vivado tends to use abusolute path. Replace the git root folder with macro `${origin_dir}` so others can restore the project on.
- Vivado tends to import the source files into project folder. Replace the `import_files` with `add_files` and point the path to the source files.
- The `create_project.tcl` is embedded in the project folder already. Remove the subfolder options in the `create_project` command.


## How to restore Vitis workspace

Open Vitis Shell in the `<repo>/vitis` directory. Run the following script to restore the platform project (contains BSP):
```
xsct mk_platform.tcl
```

You can re-run this command every time you recompile the PL code to apply the FPGA changes.

If you want to use JTAG for handling `stdout` to make `printf` work, use the previous command with the `-debug` flag:
```
xsct mk_platform.tcl -debug
```

Run the following script to recreate the system and the app projects for Vitis:
```
xsct mk_projects.tcl
```

## Enable DDR during FSBL

2 options can be used to enable DDR during FSBL.

### Build patched FSBL from source

Apply patch `fsbl.path` in the generated FSBL folder.

Digilent board requires dynamic DDR initialization. The full reference manual can be found [here](https://digilent.com/reference/programmable-logic/genesys-zu/reference-manual#main_memory).

We never figured out how to make things work this way.

### Use pre-built FSBL from Digilent

[5ev_fsbl.elf](./vitis/5ev_fsbl.elf) is the pre-built FSBL based on
Digilent's FSBL . It enables the dynamic DDR initialization and
initializes the PL during debug. The source code could be found here:
[Digilent Website]
(https://digilent.com/reference/programmable-logic/genesys-zu/demos/hello-world)
The option `FSBL_A53_TCM_ECC_EXCLUDE_VAL` has to be disabled to make the
Cortex-R core work.

## Software Errata

### XIIC driver

Xilinx's XIIC driver seems to have bug on the function `int XIic_MasterSend(XIic *InstancePtr, u8 *TxMsgPtr, int ByteCount)`. The `ByteCount` number seems to include the address byte.
Workaround: Use low level API `XIic_Send()` and `XIic_Recv()` instead.

### lwIP driver config generator

Xilinx's lwIP driver (lwip211 v1.7) will not generate macro definition of `LWIP_ALLOW_MEM_FREE_FROM_OTHER_CONTEXT` when used in raw mode. However, Xilinx's port is using memory function in the interrupt context. To fix this, please update your local Vitis' tcl sctipt:

- Modify the [`lwip2**.tcl`:L569](https://github.com/Xilinx/embeddedsw/blob/8fca1ac929453ba06613b5417141483b4c2d8cf3/ThirdParty/sw_services/lwip213/data/lwip213.tcl#L569)

move below portion out of the `if {$api_mode == "SOCKET_API"} {}` block
```
puts $lwipopts_fd "\#define LWIP_ALLOW_MEM_FREE_FROM_OTHER_CONTEXT 1"
```
