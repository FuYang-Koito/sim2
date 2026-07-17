use sensor_config::errors::SensorConfigError;
use sensor_config::sensor_scan;
use sensor_config::state::Active;
use sensor_config::SensorConfig;
use std::collections::HashMap;
use std::net::UdpSocket;
use std::ops::{Deref, DerefMut};
use std::{error::Error, result::Result};
use time::Duration;
use tokio;
use tokio::time;
use zerocopy::FromBytes;

use crate::packets::StdvUltraB2StdvPacket;

pub type UltraScanResult = HashMap<u8, Vec<u32>>;

struct UltraSensorConfig {
    inner: SensorConfig<Active>,
}

impl UltraSensorConfig {
    pub const ULTRA_MEMORY_MAP: &'static str =
        include_str!(concat!(env!("CARGO_MANIFEST_DIR"), "/resource/ultra.toml"));

    pub fn from_inner(config: SensorConfig<Active>) -> Self {
        Self { inner: config }
    }

    async fn get_spad_active(&mut self) -> Result<bool, SensorConfigError> {
        self.refresh().await?;

        let active = self
            .get("spad_dev_state")
            .await?
            .as_u8()
            .map_or(false, |v| v != 0);

        Ok(active)
    }
}

impl Deref for UltraSensorConfig {
    type Target = SensorConfig<Active>;

    fn deref(&self) -> &Self::Target {
        &self.inner
    }
}

impl DerefMut for UltraSensorConfig {
    fn deref_mut(&mut self) -> &mut Self::Target {
        &mut self.inner
    }
}

pub(crate) async fn ultra_h_roi_offsets_scan(max_scan_value: u8, h_bin_factor: u8) -> Result<UltraScanResult, Box<dyn Error>> {
    let sensors = sensor_scan::scan().await?;

    let mut datamap = UltraScanResult::new();

    if let Some(sensor_info) = sensors.first() {
        let config = SensorConfig::new(UltraSensorConfig::ULTRA_MEMORY_MAP.as_bytes())?
            .create_network_handler(
                sensor_info.serial_number,
                sensor_info.local_ip.into(),
                sensor_info.remote_ip.into(),
            )
            .dump()
            .await?
            .volatile();

        let mut config = UltraSensorConfig::from_inner(config);

        config.set("fire_enable", 0.into()).await?;
        config.set("triggers_per_ssync", 16.into()).await?;
        config.set("ssync_slots", 256.into()).await?;
        config.set("spad_h_binning_factor", h_bin_factor.into()).await?;

        for roi_h_offset in 0..max_scan_value {
            // println!("> Scanning SPAD Horizontal ROI Offset {roi_h_offset}");

            config.set("set_standby", true.into()).await?;
            let dev_active = config.get_spad_active().await?;
            assert!(!dev_active, "SPAD must be in standby mode");

            // println!("> Set spad_h_roi_offset to {}", roi_h_offset);
            config.set("spad_h_roi_offset", roi_h_offset.into()).await?;

            time::sleep(Duration::from_millis(2)).await;

            config.set("set_active", true.into()).await?;
            let dev_active = config.get_spad_active().await?;
            assert!(dev_active, "SPAD must be in active mode");

            if dev_active {
                let socket = UdpSocket::bind((sensor_info.local_ip, 8808u16))?;
                socket.set_read_timeout(Some(Duration::from_millis(100)))?;

                // println!("> Fire in oneshot mode");
                config.set("set_trigger_oneshot", true.into()).await?;

                let mut buf = vec![0u8; 4096];

                let mut npkts: u32 = 0;

                while let Ok(rxn) = socket.recv(&mut buf) {
                    if rxn > 2000 {
                        if let Some(p) = StdvUltraB2StdvPacket::ref_from_prefix(&buf[..rxn]) {
                            if !p.valid() {
                              continue;
                            }

                            let mut pxl_amps: Vec<_> =
                                p.points.iter().map(|x| x.intensity(0) as u32).collect();

                            if let Some(amps) = datamap.get(&roi_h_offset) {
                                pxl_amps = amps
                                    .iter()
                                    .zip(pxl_amps.iter())
                                    .map(|(a, b)| *a + *b)
                                    .collect();
                            }

                            datamap.insert(roi_h_offset, pxl_amps);

                            npkts += 1;
                        }
                    }

                    if npkts > 200 {
                      break;
                    }
                }
                {}

                if let Some(amps) = datamap.get_mut(&roi_h_offset) {
                    for a in amps.iter_mut() {
                        *a = *a / npkts;
                    }
                }
            }

            time::sleep(Duration::from_millis(2)).await;
        }
    }

    Ok(datamap)
}
