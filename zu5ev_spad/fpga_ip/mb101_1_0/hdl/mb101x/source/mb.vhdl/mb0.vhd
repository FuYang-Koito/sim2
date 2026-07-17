-- We added the single channel data output port.  It comes from the data that
-- gets written to register 0.  It gets shifted down by 2 bits.  That is, error
-- and warning bits are ignored.  CRC is not included.
--
--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB0
-- Title     : BiSS-Master
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
library mb;
use mb.mb.tInteger_vector;

entity mb0 is
  generic (
    -- Interface ---------------------------------------------------------------
    BusWidth   : integer := 8;                            -- BusWidth of DataBus
    AddressBus : integer := 1;   -- AddressBus (2=Bus, 1=Bus and Latch, 0=Latch)
    UseSyncIf  : integer := 1;
    UseSPI     : integer := 1;    -- Serial Interface (1=present, 0=not present)
    ----------------------------------------------------------------------------
    Slaves     : integer := 8;                               -- Number of Slaves
    Channels   : integer := 8;                             -- Number of Channels
    ----------------------------------------------------------------------------
    NumRegs       : integer := 4;             -- Ram for Registerdata (in Bytes)
    RamWidth      : integer := 8;                            -- BusWidth of Rams
    BankCount     : integer := 2;              -- Number of Banks for Sensordata
    ClkdivSensLen : integer := 5;                           -- Clockdivider Sens
    ClkdivAgsLen  : integer := 8;                    -- Clockdivider Autogetsens
    ClkdivRegLen  : integer := 7;                            -- Clockdivider Reg
    BusyCountLen  : integer := 12;                      -- Length of Busycounter
    BusySCountLen : integer := 8;
    UseReg245     : integer := 1;                       -- Usage of Testregister
    Revision      : integer := 1;                           -- Sequential number
    Version       : integer := 128                     -- Manufacturer dependent
  );
  port (
    NRES : in std_logic;                                             -- NotRESet
    CLK  : in std_logic;                                       -- CloCK (20 MHz)
    TE   : in std_logic;                                           -- TestEnable
    -- Parallel Interface ------------------------------------------------------
    CFGADR   : in  std_logic;                   -- ConFiGADRessbus: 0=Ext, 1=Int
    CFGDB    : in  std_logic;               -- ConFiGDataBus: 0=32Bit, 1=16,8Bit
    CFGSPI   : in  std_logic;              -- ConFiGSPI: 0=Parralel, 1=SPI-Modus
    NCS      : in  std_logic;                 -- Chip enable parallel (lo activ)
    ADRIN    : in  std_logic_vector(7 downto 0);                 -- Adressbus uC
    ALE      : in  std_logic;                              -- AddtessLatchEnable
    INT_NMOT : in  std_logic;                     -- switch Intel-/Motorola-mode
    NWR_E    : in  std_logic;     -- Intel: NWR (lo activ), Motorola: E (hi act)
    NRD_RNW  : in  std_logic;            -- Intel: NRD (lo activ), Motorola: RNW
    DBIN     : in  std_logic_vector(BusWidth-1 downto 0);     -- Datenbus vom uC
    DBOUT    : out std_logic_vector(BusWidth-1 downto 0);     -- Datenbus zum uC
    DBDIR    : out std_logic;            -- DataBusDirection (0:Output, 1:Input)
    -- SPI Interface -----------------------------------------------------------
    SPI_NCS  : in  std_logic;                    -- SPI Chip enable (low active)
    SPI_CLK  : in  std_logic;                          -- SPI clock (low active)
    SPI_NOE  : out std_logic;                  -- SPI Output enable (low active)
    SPI_MOSI : in  std_logic;                                    -- Serial input
    SPI_MISO : out std_logic;                                   -- Serial output
    -- BiSS Interface ----------------------------------------------------------
    MA : out std_logic_vector(1 to Channels);             -- Master Clock Output
    MO : out std_logic_vector(1 to Channels);              -- Master Data Output
    SL : in  std_logic_vector(1 to Channels);                    -- SLave Output
    -- Control -----------------------------------------------------------------
    GETSENS : in  std_logic;                         -- GETSENS (start Readsens)
    EOT     : out std_logic;                                  -- End Of Transfer
    NER_I   : in  std_logic;                          -- Not ErroR output driver
    NER_O   : out std_logic;                         -- Not ErroR input receiver
    -- DEBUG -------------------------------------------------------------------
    Q_CDM   : out std_logic;
    Q_CDS   : out std_logic;
    RESERVE : out std_logic_vector(3 downto 0);                 -- Reserve ports
    -- Not in the original IP --------------------------------------------------
    -- Data from the first slave.  It does not include the CRC.  It is shifted
    -- down by 2 bits to exclude the error and warning bits.
    first_slave_data       : out std_logic_vector(31 downto 0);
    -- This signal is high for 1 clock every time the CRC check passes.
    first_slave_data_valid : out std_logic
  );
-- synopsys translate_off
begin
  assert (BusWidth = 8 or BusWidth = 16 or BusWidth = 32)
    report "BusWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (Slaves >= 1 and Slaves <= 8)
    report "Slaves wrong - allowed only 1..8!"
    severity failure;
  assert (Channels >= 1 and Channels <= 8)
    report "Channels wrong - allowed only 1..8!"
    severity failure;
  assert (   (Slaves = 1 and Channels = 1)
          or (Slaves = 2 and (Channels = 1 or Channels = 2))
          or (Slaves = 3 and (Channels = 1 or Channels = 3))
          or (Slaves = 4 and (Channels = 1 or Channels = 2 or Channels = 4))
          or (Slaves = 5 and (Channels = 1 or Channels = 5))
          or (Slaves = 6 and (Channels = 1 or Channels = 3 or Channels = 6))
          or (Slaves = 7 and (Channels = 1 or Channels = 7))
          or (Slaves = 8 and (Channels = 1 or Channels = 2 or
                              Channels = 4 or Channels = 8)))
    report "Combination Slaves and Channels not allowed!"
    severity failure;
  assert (AddressBus = 2 or AddressBus = 1 or AddressBus = 0)
    report "AddressBus wrong - allowed only 2, 1 or 0!"
    severity failure;
  assert (UseSyncIf = 0 or UseSyncIf = 1)
    report "UseSyncIf wrong - allowed only 0 and 1!"
    severity failure;
  assert (NumRegs >= 0 and NumRegs <= 64)
    report "NumRegs wrong - allowed only 0 to 64!"
    severity failure;
  assert (UseSPI = 0 or UseSPI = 1)
    report "UseSPI wrong - allowed only 0 and 1!"
    severity failure;
  assert (RamWidth = 8 or RamWidth = 16 or RamWidth = 32)
    report "RamWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (RamWidth <= BusWidth)
    report "RamWidth wrong - RamWidth must not be greater BusWidth!"
    severity failure;
  assert (RamWidth = 8 or UseSPI = 0)
    report "RamWidth wrong - RamWidth must be 8 for SPI-Mode!"
    severity failure;
  assert (BankCount = 1 or BankCount = 2)
    report "BankCount wrong - allowed only 1 and 2!"
    severity failure;
  assert (Revision >= 0 and Revision <= 255)
    report "Revision wrong - allowed only 0..255!"
    severity failure;
  assert (Version >= 0 and Version <= 255)
    report "Version wrong - allowed only 0..255!"
    severity failure;
-- synopsys translate_on
end mb0;

library mb;
use mb.mb_vcomponents.all;

architecture syn of mb0 is
  constant SlavesPerChannel : integer := Slaves / Channels;
  ------------------------------------------------------------------------------
  type tStorage is record
    CDM : std_logic;
    CDS : std_logic;
  end record;
  signal Q : tStorage;
  -- internal bus --------------------------------------------------------------
  signal RD     : std_logic;
  signal WR     : std_logic;
  signal BSEL   : std_logic_vector(1 to 4);
  signal WDATA  : std_logic_vector(BusWidth-1 downto 0);
  signal ADR    : std_logic_vector(6 downto 0);
  signal SEL1   : std_logic;
  signal RDATA1 : std_logic_vector(BusWidth-1 downto 0);
  signal SEL6   : std_logic;
  signal RDATA6 : std_logic_vector(BusWidth-1 downto 0);
  signal SEL7   : std_logic;
  signal RDATA7 : std_logic_vector(BusWidth-1 downto 0);
  signal SEL8   : std_logic_vector(1 to Channels);
  signal RDATA8 : std_logic_vector(Channels*BusWidth-1 downto 0);
  signal SEL9   : std_logic_vector(1 to Channels);
  signal RDATA9 : std_logic_vector(Channels*BusWidth-1 downto 0);
  -- Control ram access --------------------------------------------------------
  signal DINR  : std_logic_vector(7 downto 0);
  signal DOUTR : std_logic_vector(7 downto 0);
  signal WRR   : std_logic;
  signal ADRR  : std_logic_vector(5 downto 0);
  signal MANUC : std_logic;
  -- Frame-Control -------------------------------------------------------------
  signal FRAME      : std_logic;
  signal PHASE      : std_logic;
  signal RECEIVE    : std_logic;
  signal SEND       : std_logic;
  signal INIT       : std_logic;
  signal BANKSEL    : std_logic;
  signal ENDSALL    : std_logic_vector(1 to Channels);
  signal FINISH     : std_logic_vector(1 to Channels);
  signal COKS       : std_logic_vector(0 to Channels);
  signal D_MASEL    : std_logic;
  signal D_MAOTHERS : std_logic;
  signal CDMSEL     : std_logic;
  signal CDMOTHERS  : std_logic;
  signal MOCTRL     : std_logic;
  signal ENCLK_MA   : std_logic;
  signal SAMPLE     : std_logic_vector(3 downto 0);
  signal SLSEL      : std_logic;
  signal SLALL      : std_logic_vector(1 downto 0);
  signal CDSSEL     : std_logic;
  signal RECCDSALL  : std_logic;
  signal ENCLKS     : std_logic;
  signal ENCLKA     : std_logic;
  signal MOS        : std_logic_vector(1 to Channels);
  signal RECCDS     : std_logic_vector(1 to Channels);
  signal SLSAMPLE   : std_logic_vector(Channels*4-1 downto 0);
  signal SLSSI      : std_logic_vector(1 to Channels);
  signal CDS        : std_logic_vector(1 to Channels);
  signal VALIDS     : std_logic_vector(1 to Slaves);
  signal ENDS       : std_logic_vector(0 to Channels);
  signal ENDA       : std_logic_vector(0 to Channels);
  -- Config --------------------------------------------------------------------
  signal BUSYSCOUNT : std_logic_vector(7 downto 0);
  signal FREQAGS    : std_logic_vector(7 downto 0);
  signal FREQ       : std_logic_vector(7 downto 0);
  signal SINGLEBANK : std_logic;
  signal NOCRC      : std_logic;
  signal REGVER     : std_logic;
  signal MSEL       : std_logic;
  signal HOLDCDM    : std_logic;
  signal ENMO       : std_logic;
  signal REGNUM     : std_logic_vector(5 downto 0);
  signal REGADR     : std_logic_vector(6 downto 0);
  signal WNR        : std_logic;
  signal SLAVEID    : std_logic_vector(2 downto 0);
  signal CFGCH1     : std_logic_vector(1 to Channels);
  signal CFGCH2     : std_logic_vector(1 to Channels);
  signal BISSMOD    : std_logic_vector(1 to Channels);
  signal SELSSI     : std_logic_vector(1 to Channels);
  signal ACTnSENS   : std_logic_vector(1 to Slaves);
  signal CHSEL      : std_logic_vector(1 to Channels);
  signal SLAVELOC   : std_logic_vector(1 to Channels);
  signal CFG        : std_logic_vector(32*Slaves-1 downto 0);
  -- Ram-Access ----------------------------------------------------------------
  signal WRS   : std_logic_vector(1 to Channels);
  signal ADRS  : std_logic_vector(6*Channels-1 downto 0);
  signal DINS  : std_logic_vector(RamWidth*Channels-1 downto 0);
  signal DOUTS : std_logic_vector(RamWidth*Channels-1 downto 0);
  -- Internals -----------------------------------------------------------------
  signal EOT_I : std_logic;
  signal NCLK  : std_logic;
begin
  ------------------------------------------------------------------------------
  lQ : process(NRES, EOT_I)
  begin
    if (NRES = '0') then
      Q.CDM <= '0';
      Q.CDS <= '0';
    elsif (rising_edge(EOT_I)) then
      Q.CDM <= CDMSEL;
      Q.CDS <= CDSSEL;
    end if;
  end process;

  lNCLK   : NCLK      <= not(CLK);
  lENDS0  : ENDS(0)   <= '1';
  lENDA0  : ENDA(0)   <= '1';
  lCOKS0  : COKS(0)   <= '1';
  lEOT    : EOT       <= EOT_I;
  lQ_CDM  : Q_CDM     <= Q.CDM;
  lQ_CDS  : Q_CDS     <= Q.CDS;
  ------------------------------------------------------------------------------
  X010 : mb1
    generic map(
      BusWidth      => BusWidth,
      Slaves        => Slaves,
      Channels      => Channels,
      UseSyncIf     => UseSyncIf,
      NumRegs       => NumRegs,
      RamWidth      => RamWidth,
      BankCount     => BankCount,
      BusyCountLen  => BusyCountLen,
      BusySCountLen => BusySCountLen,
      ClkdivSensLen => ClkdivSensLen,
      ClkdivRegLen  => ClkdivRegLen,
      ClkdivAgsLen  => ClkdivAgsLen,
      UseReg245     => UseReg245
    )
    port map(
      NRES    => NRES,
      CLK     => CLK,
      TE      => TE,
      RESERVE => RESERVE,
      -- Internal bus ----------------------------------------------------------
      RD     => RD,
      WR     => WR,
      BSEL   => BSEL,
      WDATA  => WDATA,
      ADR    => ADR(3 downto 0),
      SEL1   => SEL1,
      RDATA1 => RDATA1,
      -- Control ram access ----------------------------------------------------
      MANUC => MANUC,
      WRR   => WRR,
      ADRR  => ADRR,
      DINR  => DINR,
      DOUTR => DOUTR,
      -- Frame-Control ---------------------------------------------------------
      FRAME    => FRAME,
      PHASE    => PHASE,
      RECEIVE  => RECEIVE,
      SEND     => SEND,
      INIT     => INIT,
      BANKSELS => BANKSEL,
      ENDSALL  => ENDSALL(Channels),
      COKS     => COKS(Channels),
      VALIDS   => VALIDS(1 to Slaves),
      CDS      => CDS,
      -- Channel-Select --------------------------------------------------------
      D_MASEL    => D_MASEL,
      D_MAOTHERS => D_MAOTHERS,
      CDMSEL     => CDMSEL,
      CDMOTHERS  => CDMOTHERS,
      MOCTRL     => MOCTRL,
      ENCLK_MA   => ENCLK_MA,
      SAMPLE     => SAMPLE,
      SLSEL      => SLSEL,
      SLALL      => SLALL,
      CDSSEL     => CDSSEL,
      RECCDSALL  => RECCDSALL,
      SSISEL     => SELSSI(1),
      -- Config ----------------------------------------------------------------
      WNR        => WNR,
      REGADR     => REGADR,
      REGNUM     => REGNUM,
      REGVER     => REGVER,
      MSEL       => MSEL,
      SLAVEID    => SLAVEID,
      HOLDCDM    => HOLDCDM,
      FREQ       => FREQ,
      FREQAGS    => FREQAGS,
      BUSYSCOUNT => BUSYSCOUNT,
      SINGLEBANK => SINGLEBANK,
      -- Ports -----------------------------------------------------------------
      GETSENS => GETSENS,
      EOT     => EOT_I,
      NER_I   => NER_I,
      NER_O   => NER_O,
      SL      => SL(1 to Channels)
    );
  ------------------------------------------------------------------------------
  G001   : for vChannel in 1 to Channels generate
    signal first_slave_data_channel       : std_logic_vector(31 downto 0);
    signal first_slave_data_channel_valid : std_logic;
  begin
    X020 : mb2
      generic map(
        RamWidth         => RamWidth,
        SlavesPerChannel => SlavesPerChannel,
        CrcRegLength     => 16,
        UseCrcStartValue => 1
      )
      port map(
        NRES => NRES,
        CLK  => CLK,
        -- Frame-Control -------------------------------------------------------
        INIT    => INIT,
        PHASE   => PHASE,
        RECEIVE => RECEIVE,
        SEND    => SEND,
        VALIDS  => VALIDS((vChannel-1)*SlavesPerChannel+1 to vChannel*SlavesPerChannel),
        ENDSALL => ENDSALL(vChannel),
        FINISH  => FINISH(vChannel),
        ENDSI   => ENDS(vChannel-1),
        ENDSO   => ENDS(vChannel),
        ENDAI   => ENDA(vChannel-1),
        ENDAO   => ENDA(vChannel),
        COKSI   => COKS(vChannel-1),
        COKSO   => COKS(vChannel),
        ENCLKS  => ENCLKS,
        ENCLKA  => ENCLKA,
        -- Channels-Select -----------------------------------------------------
        CDS      => CDS(vChannel),
        MOS      => MOS(vChannel),
        RECCDS   => RECCDS(vChannel),
        SLSAMPLE => SLSAMPLE(vChannel*4-1 downto (vChannel-1)*4),
        SLSSI    => SLSSI(vChannel),
        -- Ram-Access ----------------------------------------------------------
        DINS     => DINS(vChannel*RamWidth-1 downto (vChannel-1)*RamWidth),
        DOUTS    => DOUTS(vChannel*RamWidth-1 downto (vChannel-1)*RamWidth),
        WRS      => WRS(vChannel),
        ADRS     => ADRS(vChannel*6-1 downto (vChannel-1)*6),
        -- Config --------------------------------------------------------------
        SLAVELOC => SLAVELOC(vChannel),
        BISSMOD  => BISSMOD(vChannel),
        SELSSI   => SELSSI(vChannel),
        ACTnSENS => ACTnSENS((vChannel-1)*SlavesPerChannel+1 to vChannel*SlavesPerChannel),
        NOCRC    => NOCRC,
        CFG      => CFG(vChannel*SlavesPerChannel*32-1 downto
                        (vChannel-1)*SlavesPerChannel*32),
        -- Not in the original IP ----------------------------------------------
        first_slave_data => first_slave_data_channel,
        first_slave_data_valid => first_slave_data_channel_valid
      );
    assign_first_slave_data : if vchannel = 1 generate
      first_slave_data <= first_slave_data_channel;
      first_slave_data_valid <= first_slave_data_channel_valid;
    end generate assign_first_slave_data;
    ----------------------------------------------------------------------------
    X080 : mb8
      generic map(
        BusWidth         => BusWidth,
        UseSyncIf        => UseSyncIf,
        RamWidth         => RamWidth,
        SlavesPerChannel => SlavesPerChannel
      )
      port map(
        NRES => NRES,
        CLK  => CLK,
        -- Internal bus --------------------------------------------------------
        RD     => RD,
        WR     => WR,
        BSEL   => BSEL,
        WDATA  => WDATA,
        ADR    => ADR(4 downto 0),
        SEL8   => SEL8(vChannel),
        RDATA8 => RDATA8(vChannel*BusWidth-1 downto (vChannel-1)*BusWidth),
        -- Config data ---------------------------------------------------------
        CFG => CFG(vChannel*SlavesPerChannel*32-1 downto (vChannel-1)*SlavesPerChannel*32)
      );
    ----------------------------------------------------------------------------
    X090 : mb9
      generic map(
        BusWidth               => BusWidth,
        UseSyncIf              => UseSyncIf,
        RamWidth               => RamWidth,
        BankCount              => BankCount,
        SlavesPerChannel       => SlavesPerChannel,
        UseRegisteredRamInputs => 0
      )
      port map(
        NRES => NRES,
        CLK  => CLK,
        -- Internal bus --------------------------------------------------------
        RD     => RD,
        WR     => WR,
        BSEL   => BSEL,
        WDATA  => WDATA,
        ADR    => ADR(5 downto 0),
        SEL9   => SEL9(vChannel),
        RDATA9 => RDATA9(vChannel*BusWidth-1 downto (vChannel-1)*BusWidth),
        -- Master ram access ---------------------------------------------------
        WRS   => WRS(vChannel),
        ADRS  => ADRS(vChannel*6-1 downto (vChannel-1)*6),
        DINS  => DINS(vChannel*RamWidth-1 downto (vChannel-1)*RamWidth),
        DOUTS => DOUTS(vChannel*RamWidth-1 downto (vChannel-1)*RamWidth),
        -- Control -------------------------------------------------------------
        BANKSEL => BANKSEL
      );
  end generate;
  ------------------------------------------------------------------------------
  X040 : mb4
    generic map(
      BusWidth         => BusWidth,
      AddressBus       => AddressBus,
      UseSyncIf        => UseSyncIf,
      Channels         => Channels,
      SlavesPerChannel => SlavesPerChannel,
      UseSPI           => UseSPI,
      RamWidth         => RamWidth
    )
    port map(
      NRES => NRES,
      CLK  => CLK,
      TE   => TE,
      -- Extern Parallel -------------------------------------------------------
      CFGADR   => CFGADR,
      CFGDB    => CFGDB,
      CFGSPI   => CFGSPI,
      NCS      => NCS,
      ADRIN    => ADRIN,
      ALE      => ALE,
      INT_NMOT => INT_NMOT,
      NWR_E    => NWR_E,
      NRD_RNW  => NRD_RNW,
      DBIN     => DBIN,
      DBOUT    => DBOUT,
      DBDIR    => DBDIR,
      -- Extern SPI ------------------------------------------------------------
      SPI_NCS  => SPI_NCS,
      SPI_CLK  => SPI_CLK,
      SPI_NOE  => SPI_NOE,
      SPI_MOSI => SPI_MOSI,
      SPI_MISO => SPI_MISO,
      -- Internal bus ----------------------------------------------------------
      RD     => RD,
      WR     => WR,
      BSEL   => BSEL,
      WDATA  => WDATA,
      ADR    => ADR,
      SEL1   => SEL1,
      RDATA1 => RDATA1,
      SEL6   => SEL6,
      RDATA6 => RDATA6,
      SEL7   => SEL7,
      RDATA7 => RDATA7,
      SEL8   => SEL8,
      RDATA8 => RDATA8,
      SEL9   => SEL9,
      RDATA9 => RDATA9
    );
  ------------------------------------------------------------------------------
  X050 : mb5
    generic map(
      Slaves   => Slaves,
      Channels => Channels
    )
    port map(
      NRES => NRES,
      CLK  => CLK,
      NCLK => NCLK,
      TE   => TE,
      -- Configuration ---------------------------------------------------------
      FREQ0    => FREQ(0),
      ENMO     => ENMO,
      CHSEL    => CHSEL,
      SLAVELOC => SLAVELOC,
      CFGCH1   => CFGCH1,
      CFGCH2   => CFGCH2,
      -- Frame-Control ---------------------------------------------------------
      RECEIVE    => RECEIVE,
      D_MASEL    => D_MASEL,
      D_MAOTHERS => D_MAOTHERS,
      CDMSEL     => CDMSEL,
      CDMOTHERS  => CDMOTHERS,
      MOCTRL     => MOCTRL,
      ENCLK_MA   => ENCLK_MA,
      SAMPLE     => SAMPLE,
      ENCLKS     => ENCLKS,
      ENCLKA     => ENCLKA,
      --------------------------------------------------------------------------
      CDS       => CDS,
      MOS       => MOS,
      RECCDS    => RECCDS,
      FINISH    => FINISH,
      SLSAMPLE  => SLSAMPLE,
      BISSMOD   => BISSMOD,
      SELSSI    => SELSSI,
      SLSSI     => SLSSI,
      SLSEL     => SLSEL,
      SLALL     => SLALL,
      CDSSEL    => CDSSEL,
      RECCDSALL => RECCDSALL,
      -- BiSS-Ports ------------------------------------------------------------
      MA => MA,
      MO => MO,
      SL => SL
    );
  ------------------------------------------------------------------------------
  X060 : mb6
    generic map(
      BusWidth  => BusWidth,
      UseSyncIf => UseSyncIf,
      RamWidth  => 8, --RamWidth,
      NumRegs   => NumRegs
    )
    port map(
      NRES => NRES,
      CLK  => CLK,
      -- Internal bus --------------------------------------------------------
      RD     => RD,
      WR     => WR,
      BSEL   => BSEL,
      WDATA  => WDATA,
      ADR    => ADR(5 downto 0),
      SEL6   => SEL6,
      RDATA6 => RDATA6,
      -- Master ram access ---------------------------------------------------
      DOUTR => DOUTR,
      DINR  => DINR,
      WRR   => WRR,
      ADRR  => ADRR,
      -- Control -------------------------------------------------------------
      MANUC => MANUC
    );
  ------------------------------------------------------------------------------
  X070 : mb7
    generic map(
      BusWidth         => BusWidth,
      UseSyncIf        => UseSyncIf,
      RamWidth         => RamWidth,
      Slaves           => Slaves,
      Channels         => Channels,
      SlavesPerChannel => SlavesPerChannel,
      Revision         => Revision,
      Version          => Version
    )
    port map(
      NRES => NRES,
      CLK  => CLK,
      -- Internal bus ----------------------------------------------------------
      RD     => RD,
      WR     => WR,
      BSEL   => BSEL,
      WDATA  => WDATA,
      ADR    => ADR(3 downto 0),
      SEL7   => SEL7,
      RDATA7 => RDATA7,
      -- Config data -----------------------------------------------------------
      WNR        => WNR,
      REGADR     => REGADR,
      REGNUM     => REGNUM,
      REGVER     => REGVER,
      MSEL       => MSEL,
      SLAVEID    => SLAVEID,
      HOLDCDM    => HOLDCDM,
      FREQ       => FREQ,
      FREQAGS    => FREQAGS,
      BUSYSCOUNT => BUSYSCOUNT,
      SINGLEBANK => SINGLEBANK,
      NOCRC      => NOCRC,
      ENMO       => ENMO,
      CHSEL      => CHSEL,
      SLAVELOC   => SLAVELOC,
      CFGCH1     => CFGCH1,
      CFGCH2     => CFGCH2,
      ACTnSENS   => ACTnSENS
    );
    ----------------------------------------------------------------------------
end syn;
