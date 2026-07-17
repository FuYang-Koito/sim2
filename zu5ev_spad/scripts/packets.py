import ctypes

class CommonHeader(ctypes.Structure):
    _fields_ = [
        ("pixel_id", ctypes.c_uint16),
        ("threshold_0", ctypes.c_uint16),
        ("threshold_1", ctypes.c_uint16),
        ("threshold_2", ctypes.c_uint16),
        ("bn", ctypes.c_uint16),
        ("sum_bi", ctypes.c_uint16),
        ("ref_max_inten", ctypes.c_uint16),
        ("ref_max_pos", ctypes.c_uint16),
        ("far_max_inten", ctypes.c_uint16),
        ("max_bi", ctypes.c_uint16)
    ]
        
class Echo(ctypes.Structure):
    _fields_ = [
        ("intensity", ctypes.c_uint16),
        ("position", ctypes.c_uint16),
        ("hf_start_i", ctypes.c_uint16),
        ("hf_start_f", ctypes.c_uint16),
        ("hf_end_i", ctypes.c_uint16),
        ("hf_end_f", ctypes.c_uint16),
        ("echo_start", ctypes.c_uint16),
        ("echo_end", ctypes.c_uint16),
        ("valley_min_strength", ctypes.c_uint16),
        ("far_peak_pos", ctypes.c_uint16),
        ("peak_min_strength", ctypes.c_uint16),
        ("flags", ctypes.c_uint16),
    ]
    
class Pixel(ctypes.Structure):
    _fields_ = [
        ("header", CommonHeader),
        ("echoes", Echo * 3)
    ]

class SPADRawPacket(ctypes.Structure):
    _pack_ = 2
    _fields_ = [
        ("signature", ctypes.c_uint32),
        ("sequence_id", ctypes.c_uint32),
        ("_rsv14", ctypes.c_uint8 * 14),
        ("encoder", ctypes.c_uint32),
        ("dir", ctypes.c_uint32),
        ("tsu", ctypes.c_uint64),
        ("pixels", Pixel * 8),
        ("_crc", ctypes.c_uint16 * 2)
    ]


class SPADRawAmbPacket(ctypes.Structure):
    _pack_ = 2
    _fields_ = [
        ("signature", ctypes.c_uint32),
        ("sequence_id", ctypes.c_uint32),
        ("_rsv14", ctypes.c_uint8 * 14),
        ("encoder", ctypes.c_uint32),
        ("dir", ctypes.c_uint32),
        ("tsu", ctypes.c_uint64),
        ("amb_data", ctypes.c_uint32 * 192)
    ]


