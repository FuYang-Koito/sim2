#
# This file was created by Xilinx Vitis tool.
#


#
# tools
#

RM = rm -f
RMDIR = rm -rf

BUILD_CONFIG = Debug

ifeq ($(Config),Release)
	BUILD_CONFIG := Release
endif

CWD = $(shell pwd)
WSDIR = $(subst \,/,$(CWD))

#
# variables
#

SDCARD_GEN = sdcard_gen

XPFM_PATH = $(WSDIR)/spad-platform/export/spad-platform/spad-platform.xpfm
SYS_CONFIG = spad-platform
BIF_PATH = $(WSDIR)/system.bif

BITSTREAM_PATH = $(WSDIR)/spad-app/_ide/bitstream/top_wrapper.bit
SD_FILES = --elf $(WSDIR)/spad-app/$(BUILD_CONFIG)/spad-app.elf,psu_cortexa53_0 \
	--elf $(WSDIR)/spad-probing-app/$(BUILD_CONFIG)/spad-probing-app.elf,psu_cortexa53_1 \
	--elf $(WSDIR)/real-time/$(BUILD_CONFIG)/real-time.elf,psu_cortexr5_0

#
# primary build targets
#

package:
	${SDCARD_GEN} --xpfm ${XPFM_PATH} --sys_config ${SYS_CONFIG} --bif ${BIF_PATH} --bitstream ${BITSTREAM_PATH} ${SD_FILES}

clean:
	$(RMDIR) ./_sds
	${RMDIR} package

.PHONY: all package clean

all: package