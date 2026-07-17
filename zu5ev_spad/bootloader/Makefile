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
DOMAINS = standalone_domain
BIF_PATH = $(WSDIR)/system.bif

BITSTREAM_PATH = $(WSDIR)/ssbl/_ide/bitstream/top_wrapper.bit
SD_FILES = --elf $(WSDIR)/ssbl/$(BUILD_CONFIG)/ssbl.elf,psu_cortexa53_0

#
# primary build targets
#

package:
	${SDCARD_GEN} --xpfm ${XPFM_PATH} --sys_config ${SYS_CONFIG} --bif ${BIF_PATH} --bitstream ${BITSTREAM_PATH} ${SD_FILES}

clean:
	$(RMDIR) ./_sds ./sd_card
	${RMDIR} package

.PHONY: all package clean

all: package