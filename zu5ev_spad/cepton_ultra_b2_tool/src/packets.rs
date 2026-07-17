
use zerocopy_derive::{FromBytes, FromZeroes};

#[derive(FromZeroes, FromBytes)]
#[repr(C, packed(1))]
pub(crate) struct StdvPoint {
    distances: [u16; 2],
    mixed_data1: u16,
    mixed_data2: u8,
}

impl StdvPoint {
    #[allow(dead_code)]
    pub fn distance(&self, e: usize) -> u32 {
        self.distances[e] as u32
    }

    pub fn intensity(&self, e: usize) -> u16 {
        if e == 0 {
            self.mixed_data1 & 0x3FF
        } else {
            ((self.mixed_data1 >> 10) & 0x2F) | (((self.mixed_data2 & 0xF) as u16) << 6)
        }
    }

    #[allow(dead_code)]
    pub fn ambvalue(&self) -> u32 {
        let a = self.intensity(0) as u32;
        let b = self.intensity(1) as u32;
        (b << 10) | a
    }
}

#[derive(FromZeroes, FromBytes)]
#[repr(C, packed(4))]
pub(crate) struct StdvUltraB2StdvPacket {
    pub signature: u32,
    pub header_version: u8,
    pub header_size: u8,
    pub flags: u16,
    pub reference_systime_usec: i64,
    pub point_version: u8,
    pub point_size: u8,
    pub point_count: u16,
    pub seq_id: u32,
    _reserved: u32,
    laser_powers: [u8; 40],

    encoder: u32,
    extra_flags: u32,
    pub points: [StdvPoint; 520],
}

impl StdvUltraB2StdvPacket {
    const STDV: u32 = 0x56445453;

    pub fn valid(&self) -> bool {
        self.signature == Self::STDV
    }

    #[allow(dead_code)]
    pub fn enc_x(&self) -> u32 {
        self.encoder & 0xFFFFF
    }

    #[allow(dead_code)]
    pub fn enc_z(&self) -> u32 {
        self.encoder >> 20
    }
}
