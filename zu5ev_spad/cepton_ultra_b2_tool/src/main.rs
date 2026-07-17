use std::vec;

use iced::{
    self,
    widget::{
        button, horizontal_rule, horizontal_space, pick_list, slider, text, vertical_space, Row,
    },
    window,
};

use iced_aw::Spinner;
use iced_aw::{number_input::NumberInput, style::NumberInputStyles};

use plotters::{
    self,
    chart::LabelAreaPosition,
    element::Rectangle,
    series::LineSeries,
    style::{AsRelative, Color, IntoFont, Palette, Palette99, ShapeStyle, BLACK, WHITE},
};

use iced::{
    executor,
    widget::{
        canvas::{Cache, Frame, Geometry},
        row, Column, Container,
    },
    Alignment, Application, Command, Element, Length, Settings, Size, Theme,
};

use plotters::prelude::ChartBuilder;
use plotters_backend::DrawingBackend;
use plotters_iced::{Chart, ChartWidget};

pub mod packets;
pub mod scan;

use scan::{ultra_h_roi_offsets_scan, UltraScanResult};

const LINE_LABELS: [&str; 3] = ["Top", "Middle", "Bottom"];

#[allow(dead_code)]
#[derive(Debug, Clone)]
enum Message {
    NewData(UltraScanResult),
    NewScan,
    Nop,
    SelectNewPixel(usize, i32),
    ScanRangeChanged(u8),
    HRoiBinFactorChanged(u8),
    AxisYScaleChanged(f32),
}

struct DigitalChart {
    pub(crate) data: UltraScanResult,
    cache: Cache,
    pub(crate) selected_pixels: [Option<i32>; 3],
    pub(crate) y_axis_scale: f32,
}

impl DigitalChart {
    fn new() -> Self {
        Self {
            data: UltraScanResult::new(),
            cache: Cache::new(),
            selected_pixels: [None; 3],
            y_axis_scale: 1.0,
        }
    }

    fn set_data(&mut self, data: UltraScanResult) {
        let _ = std::mem::replace(&mut self.data, data);
    }

    fn view(&self) -> Element<Message> {
        let chart = ChartWidget::new(self)
            .width(Length::Fill)
            .height(Length::Fill);

        chart.into()
    }
}

impl Chart<Message> for DigitalChart {
    type State = ();

    #[inline]
    fn draw<F: Fn(&mut Frame)>(&self, bounds: Size, draw_fn: F) -> Geometry {
        self.cache.draw(bounds, draw_fn)
    }

    fn build_chart<DB: DrawingBackend>(&self, _state: &Self::State, mut chart: ChartBuilder<DB>) {
        let y_max = std::cmp::max((800f32 * self.y_axis_scale) as u32, 10);

        let mut cc = chart
            .caption("Horizontal ROI Offset Signal", ("sans-serif", 20))
            .set_label_area_size(LabelAreaPosition::Left, (4).percent())
            .set_label_area_size(LabelAreaPosition::Bottom, (4).percent())
            .margin((2).percent())
            .build_cartesian_2d(0usize..128usize, 0_u32..y_max)
            .expect("failed to build chart");

        cc.configure_mesh()
            .bold_line_style(plotters::style::colors::BLACK.mix(0.1))
            .light_line_style(plotters::style::colors::BLACK.mix(0.05))
            .axis_style(ShapeStyle::from(plotters::style::colors::BLACK.mix(0.45)).stroke_width(1))
            .y_labels(10)
            .x_labels(100)
            .y_label_style(
                ("sans-serif", 15)
                    .into_font()
                    .color(&plotters::style::colors::BLACK.mix(0.65)),
            )
            .x_desc("H ROI Offset")
            .y_desc("Signal")
            .draw()
            .expect("failed to draw chart mesh");

        if self.data.is_empty() {
            return;
        }

        let labels = vec!["Top", "Middle", "Bottom"];

        for (i, pixel_id) in self.selected_pixels.iter().enumerate() {
            let mut keys: Vec<_> = self.data.keys().map(|k| *k).collect();

            keys.sort();

            if let Some(pxl) = pixel_id {
                let color = Palette99::pick(i);

                let series = LineSeries::new(
                    keys.iter()
                        .map(|k| (*k as usize, self.data[k][*pxl as usize])),
                        color.filled(),
                )
                .point_size(4);

                cc.draw_series(series)
                    .expect("unable to draw!")
                    .label(labels[i])
                    .legend(move |(x, y)| {
                        Rectangle::new([(x - 5, y - 5), (x + 5, y + 5)], color.filled())
                    });
            }
        }

        cc.configure_series_labels()
            .background_style(&WHITE.mix(0.8))
            .border_style(&BLACK)
            .draw()
            .expect("unable to draw");
    }
}

struct State {
    chart: DigitalChart,
    max_scan_value: u8,
    h_bin_factor: u8,
    enabled: bool,
}

impl Application for State {
    type Message = self::Message;
    type Executor = executor::Default;
    type Flags = ();
    type Theme = Theme;

    fn new(_flags: Self::Flags) -> (Self, Command<Self::Message>) {
        (
            Self {
                chart: DigitalChart::new(),
                max_scan_value: 105,
                h_bin_factor: 1,
                enabled: true,
            },
            Command::none(),
        )
    }

    fn title(&self) -> String {
        "Ultra ROI H Offset Scan".to_owned()
    }

    fn update(&mut self, message: Self::Message) -> Command<Self::Message> {
        match message {
            Message::NewData(new_data) => {
                self.chart.set_data(new_data);
                self.enabled = true;
            }
            Message::NewScan => {
                self.chart.cache.clear();
                self.enabled = false;

                return Command::perform(
                    ultra_h_roi_offsets_scan(self.max_scan_value, self.h_bin_factor),
                    |scan_data| {
                        if let Ok(newdata) = scan_data {
                            Message::NewData(newdata)
                        } else {
                            Message::Nop
                        }
                    },
                );
            }
            Message::SelectNewPixel(i, pxl) => {
                self.chart.selected_pixels[i] = Some(pxl);
            }
            Message::ScanRangeChanged(new_value) => {
                self.max_scan_value = new_value;
            }
            Message::HRoiBinFactorChanged(new_value) => {
                self.h_bin_factor = new_value;
            }
            Message::AxisYScaleChanged(scale) => {
                self.chart.y_axis_scale = scale;
            }
            _ => {}
        };

        self.chart.cache.clear();

        Command::none()
    }

    fn view(&self) -> Element<'_, Self::Message> {
        let pixels: Vec<_> = (0..520).collect();

        let mut chart_ctrls = Row::new()
            .padding(10)
            .height(Length::Shrink)
            .align_items(Alignment::Center);

        if !self.enabled {
            chart_ctrls = chart_ctrls.push(horizontal_space(10)).push(Spinner::new());
        } else {
            chart_ctrls = chart_ctrls.push(button("Scan").on_press(Message::NewScan));
        }

        let mut content = Column::new()
            .spacing(20)
            .align_items(Alignment::Start)
            .width(Length::Fill)
            .height(Length::Fill)
            .push(chart_ctrls)
            .push(
                row![
                    NumberInput::new(self.max_scan_value, 120, Message::ScanRangeChanged)
                        .style(NumberInputStyles::Default)
                        .step(1),
                    horizontal_space(10),
                    text(format!("Scan range [0, {})", self.max_scan_value)),
                ]
                .padding(10),
            )
            .push(
              row![
                  NumberInput::new(self.h_bin_factor, 21, Message::HRoiBinFactorChanged)
                      .style(NumberInputStyles::Default)
                      .step(1),
                  horizontal_space(10),
                  text(format!("H ROI Binning Factor: {}", self.h_bin_factor)),
              ]
              .padding(10),
          );

        for (i, pixel_id) in self.chart.selected_pixels.iter().enumerate() {
            content = content.push(row![
                text(format!("{} Pixel:", LINE_LABELS[i])),
                horizontal_space(10),
                pick_list(pixels.clone(), *pixel_id, move |p| {
                    Message::SelectNewPixel(i, p)
                })
                .placeholder("Choose a pixel..."),
                horizontal_space(40),
            ]);
        }

        content = content
            .push(horizontal_rule(10))
            .push(row![
                slider(
                    0.1f32..=1.0f32,
                    self.chart.y_axis_scale,
                    Message::AxisYScaleChanged
                )
                .width(400)
                .step(0.02),
                horizontal_space(10),
                text(format!("Y Scale {:.2}", self.chart.y_axis_scale)),
            ])
            .push(vertical_space(5))
            .push(self.chart.view());

        Container::new(content)
            .width(Length::Fill)
            .height(Length::Fill)
            .padding(5)
            .center_x()
            .center_y()
            .into()
    }
}

fn main() {
    State::run(Settings {
        antialiasing: true,
        window: window::Settings {
            size: (1200, 800),
            ..window::Settings::default()
        },
        ..Settings::default()
    })
    .unwrap();
}
