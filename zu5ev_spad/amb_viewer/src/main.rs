use minifb::{Key, Scale, ScaleMode, Window, WindowOptions};
use std::net::{Ipv4Addr, UdpSocket};
use std::sync::mpsc::{channel, Receiver};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

use clap::Parser;
use zerocopy::FromBytes;

mod packets;

use packets::*;

#[derive(Parser, Debug)]
struct Args {
    /// for .pcd file header `WIDTH` field
    #[clap(
        short = 'i',
        long = "interface-ip-address",
        value_name = "IFF_ADDR",
        value_parser,
        help = "ip of interface to capture the packets"
    )]
    iff_address: Option<Ipv4Addr>,
}

struct ImageBuffers {
    pub(self) ambvalues: Vec<u32>,
    pub(self) disatnces: Vec<u32>,
}

impl ImageBuffers {
    pub fn new() -> Self {
        Self {
            ambvalues: Vec::new(),
            disatnces: Vec::new(),
        }
    }
}

fn udp_recv_task(
    iff_address: Ipv4Addr,
    shm: Arc<Mutex<Option<ImageBuffers>>>,
    closed: Receiver<()>,
) {
    let iff = format!("{}:8808", iff_address);
    let sk = UdpSocket::bind(iff).expect("Unable to create udp socket");

    sk.set_read_timeout(Some(Duration::from_millis(500)))
        .expect("Unable to set timeout");

    let mut buf = [0; 4096];
    let mut buffers = ImageBuffers::new();

    let mut prev_parity: bool = false;
    let mut prev_x_enc: Option<u32> = None;

    let mut pkts = 0;

    loop {
        // if we recieved the closed event, break
        if closed.try_recv().is_ok() {
            break;
        }

        if let Ok(n) = sk.recv(&mut buf) {
            if n < 2000 {
                continue;
            }

            let data = &buf[..n];

            if let Some(p) = StdvUltraB2StdvPacket::ref_from_prefix(data) {
                if !p.valid() || p.enc_x() == 0 {
                    continue;
                }

                if prev_x_enc.is_none() {
                    prev_x_enc = Some(p.enc_x());
                }

                let prev_enc = prev_x_enc.unwrap();

                let parity = p.enc_x() > prev_enc;

                pkts += 1;

                if parity != prev_parity || pkts > 199 {
                    let new = std::mem::replace(&mut buffers, ImageBuffers::new());

                    if let Ok(mut m) = shm.lock() {
                        m.replace(new);
                    }

                    pkts = 0;
                }

                prev_parity = parity;
                prev_x_enc = Some(p.enc_x());

                // if p.sequence_id != 0 && f.is_empty() {
                //     continue;
                // }

                // if p.sequence_id == 0 {
                //     let new = std::mem::replace(&mut f, Vec::new());

                //     if let Ok(mut m) = shm.lock() {
                //         m.replace(new);
                //     }
                // }
                let ambvalues = p.points.iter().map(|x| x.intensity(0) as u32);
                let distances = p.points.iter().map(|x| x.distance(0));

                buffers.ambvalues.extend(ambvalues);
                buffers.disatnces.extend(distances);
            }
        }
    }
}

const WIDTH: usize = 520;

fn main() {
    let (tx, rx) = channel();
    let shm = Arc::new(Mutex::new(None));
    let shmc = shm.clone();

    let args = Args::parse();

    let iff_address = args.iff_address.unwrap_or(Ipv4Addr::UNSPECIFIED);

    let handle = thread::spawn(move || {
        udp_recv_task(iff_address, shmc, rx);
    });

    let mut window = Window::new(
        "Ambient Viewer - Press ESC to exit",
        WIDTH,
        256,
        WindowOptions {
            resize: true,
            scale_mode: ScaleMode::AspectRatioStretch,
            scale: Scale::X4,
            ..WindowOptions::default()
        },
    )
    .expect("Unable to open Window");

    let mut u32_buffer: Vec<u32> = vec![0; 520 * 200];

    while window.is_open() && !window.is_key_down(Key::Escape) {
        let mut data: Option<_> = None;

        if let Ok(mut m) = shm.lock() {
            data = m.take();
        }

        if let Some(buf) = data {
            let sep = vec![0u32; WIDTH * 2];
            let bitmap = buf.ambvalues;//[buf.ambvalues, sep, buf.disatnces].concat();
            let _ = std::mem::replace(&mut u32_buffer, bitmap);
        }

        window
            .update_with_buffer(&u32_buffer, WIDTH, u32_buffer.len() / WIDTH)
            .unwrap();
    }

    // send the closed event
    let _ = tx.send(());

    // wait the thread to join
    handle.join().expect("Unable to join thread");
}
