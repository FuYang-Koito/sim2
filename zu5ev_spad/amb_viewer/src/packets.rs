
use zerocopy_derive::{FromBytes, FromZeroes};

#[derive(FromZeroes, FromBytes)]
#[repr(C, packed(1))]
pub(crate) struct StdvPoint {
    distances: [u16; 2],
    mixed_data1: u16,
    mixed_data2: u8,
}

impl StdvPoint {
    pub fn distance(&self, e: usize) -> u32 {
        self.distances[e] as u32
    }

    pub fn intensity(&self, e: usize) -> u16 {
        if e == 0 {
            self.mixed_data1 & 0x3FF
        } else {
            (self.mixed_data1 >> 10) | (((self.mixed_data2 & 0xF) as u16) << 6)
        }
    }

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
    laser_powers: [u8; 24],
    _reserved: u32,

    encoder: u32,
    extra_flags: u32,
    pub points: [StdvPoint; 520],
}

impl StdvUltraB2StdvPacket {
    const STDV: u32 = 0x56445453;

    pub fn valid(&self) -> bool {
        self.signature == Self::STDV
    }

    pub fn enc_x(&self) -> u32 {
        self.encoder & 0xFFFFF
    }

    pub fn enc_z(&self) -> u32 {
        self.encoder >> 20
    }
}


#[derive(FromZeroes, FromBytes)]
#[repr(C, packed(2))]
pub(crate) struct UltraB2AmbientPacket {
    pub signature: u32,
    pub sequence_id: u32,
    _rsv: [u8; 14],
    pub encoder: u32,
    _mixed_data: u32,
    _tsu: u64,
    pub data: [u8; 320 * 4],
}

impl UltraB2AmbientPacket {
    const CSI2: u32 = 0x32495343;

    pub fn valid(&self) -> bool {
        self.signature == Self::CSI2
    }

    pub fn enc_x(&self) -> u32 {
        self.encoder & 0xFFFFF
    }

    pub fn ambv_decoded(&self) -> Vec<u32> {
        self.data
            .chunks(4)
            .map(|c| {
                let b : Vec<_> = c.iter().map(|x| *x as u32).collect();
                // let raw0 = (b[0] << 4) | (b[2] & 0xf);
                // let raw1 = (b[1] << 4) | ((b[2] >> 4) & 0xf);
                // raw0 | (raw1 << 12)
                let raw0 = (b[2] << 4) | ((b[0] >> 4) & 0xf);
                let raw1 = ((b[1] >> 2) << 4) | (b[0] & 0xf);
                raw0 | (raw1 << 12)
            })
            .collect()
    }
}
