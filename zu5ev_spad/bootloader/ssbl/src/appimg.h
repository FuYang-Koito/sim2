#pragma once

#include "system_config.h"
#include "tftp_ctx.h"

extern bool appimg_valid;

int verify_and_update_appimg(const appimg_state *appimg);

bool verify_appimg(const BootInfo *b);
