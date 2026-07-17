--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB4
-- Title     : uC-Interface Logik and Arbiter
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz : Erste Version
-- X  Sz : UseTristate und UseLatch durch UseSyncIf ersetzt
-- X  Sz : ADRL nur im Parallel-modus setzen
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mb4 is
  generic(
    BusWidth         : integer := 32;
    AddressBus       : integer := 1;
    UseSyncIf        : integer := 0;
    Channels         : integer := 8;
    SlavesPerChannel : integer := 1;
    UseSPI           : integer := 1;
    RamWidth         : integer := 8
  );
  port(
    NRES : in std_logic;                                             -- NotRESet
    CLK  : in std_logic;                                                -- CLocK
    TE   : in  std_logic;                                          -- TestEnable
    -- Extern Parallel ---------------------------------------------------------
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
    -- Extern SPI --------------------------------------------------------------
    SPI_NCS  : in  std_logic;                    -- SPI Chip enable (low active)
    SPI_CLK  : in  std_logic;                          -- SPI clock (low active)
    SPI_NOE  : out std_logic;                  -- SPI Output enable (low active)
    SPI_MOSI : in  std_logic;                                    -- Serial input
    SPI_MISO : out std_logic;                                   -- Serial output
    -- Internal bus ------------------------------------------------------------
    RD    : out std_logic;                                               -- Read
    WR    : out std_logic;                                              -- Write
    BSEL  : out std_logic_vector(1 to 4);   -- Byteselect for 16-/ 32-Bit access
    WDATA : out std_logic_vector(BusWidth-1 downto 0);    -- Write data uc -> mb
    ADR   : out std_logic_vector(6 downto 0);                -- Adressbus intern
                                   -- Block 1 (Fsm BiSS frame and control frame)
    SEL1   : out std_logic;                                        -- Select mb1
    RDATA1 : in  std_logic_vector(BusWidth-1 downto 0);   -- Read data mb1 -> uc
                                                   -- Block 6 (Control data ram)
    SEL6   : out std_logic;                                        -- Select mb6
    RDATA6 : in  std_logic_vector(BusWidth-1 downto 0);   -- Read data mb6 -> uc
                                                         -- Block 7 (Config ram)
    SEL7   : out std_logic;                                        -- Select mb7
    RDATA7 : in  std_logic_vector(BusWidth-1 downto 0);   -- Read data mb7 -> uc
                                         -- Block 8 (Data channel parameter ram)
    SEL8   : out std_logic_vector(1 to Channels);                  -- Select mb8
    RDATA8 : in  std_logic_vector(Channels*BusWidth-1 downto 0);-- Read data mb8
                                                   -- Block 9 (process data ram)
    SEL9   : out std_logic_vector(1 to Channels);                  -- Select mb9
    RDATA9 : in  std_logic_vector(Channels*BusWidth-1 downto 0) -- Read data mb9
  );
-- synopsys translate_off
begin
  assert (BusWidth = 8 or BusWidth = 16 or BusWidth = 32)
    report "BusWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (Channels >= 1 and Channels <= 8)
    report "Channels wrong - allowed only 1..8!"
    severity failure;
  assert (AddressBus = 2 or AddressBus = 1 or AddressBus = 0)
    report "AddressBus wrong - allowed only 2, 1 or 0!"
    severity failure;
  assert (UseSyncIf = 0 or UseSyncIf = 1)
    report "UseSyncIf wrong - allowed only 0 and 1!"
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
    -- synopsys translate_on
end mb4;

library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_arith.all;
library dlib;
use dlib.dlib_vcomponents.icgo;
library mb;
use mb.mb.minimum;
use mb.mb_vcomponents.mbz402;
--------------------------------------------------------------------------------
architecture syn of mb4 is
  type tUsed_BusWidth is (e8, e16, e32);
  signal USED_BUSWIDTH : tUsed_BusWidth;
  signal Q_ADRL        : std_logic_vector(7 downto 0);            -- Adresslatch
  signal SPI_ADR       : std_logic_vector(7 downto 0);        -- Adresslatch SPI
  signal SPI_NRD       : std_logic;                  -- ReadSignal SPI-Interface
  signal SPI_NWR       : std_logic;                 -- WriteSignal SPI-Interface
  signal SPI_WDATA     : std_logic_vector(7 downto 0);
  signal SPI_RDATA     : std_logic_vector(7 downto 0);
  signal ADRSEL        : std_logic_vector(7 downto 0);    -- selected adressbits
  signal DBINSEL       : std_logic_vector(7 downto 0);
  signal RDATASEL      : std_logic_vector(BusWidth-1 downto 0);
  -- ClockGating signals for WR
  signal NWR_SPI    : std_logic;
  signal NWR_SPI_CE : std_logic;
  signal NWR_INT    : std_logic;
  signal NWR_INT_CE : std_logic;
  signal NWR_MOT    : std_logic;
  signal NWR_MOT_CE : std_logic;
  signal nNWR_E     : std_logic;
begin
  ------------------------------------------------------------------------------
  GSPI : if (UseSPI = 1) generate
    XSPI : mbz402
      port map (
        NRES  => NRES,
        TE    => TE,
        NCS   => SPI_NCS,
        SCK   => SPI_CLK,
        MOSI  => SPI_MOSI,
        RDATA => SPI_RDATA,
        MISO  => SPI_MISO,
        NOE   => SPI_NOE,
        NRD   => SPI_NRD,
        NWR   => SPI_NWR,
        ADR   => SPI_ADR,
        WDATA => SPI_WDATA
      );
  end generate;
  ------------------------------------------------------------------------------
  G402 : if (AddressBus = 1 or AddressBus = 0) generate          -- AddressLatch
    G402_0 : if (UseSyncIf = 0) generate
      lADRL_0: process(NRES, ALE)
      begin
        if (NRES = '0') then
          Q_ADRL <= (others => '1');
        elsif (falling_edge(ALE)) then
          if (NCS = '0' and (UseSPI = 0 or CFGSPI = '0')) then
            Q_ADRL <= DBIN(7 downto 0);
          end if;
        end if;
      end process;
    end generate;
    G402_1 : if (UseSyncIf = 1) generate
      lADRL_1: process(NRES, CLK)
      begin
        if (NRES = '0') then
          Q_ADRL <= (others => '1');
        elsif (rising_edge(CLK)) then
          if (ALE = '1' and NCS = '0' and (UseSPI = 0 or CFGSPI = '0')) then
            Q_ADRL <= DBIN(7 downto 0);
          end if;
        end if;
      end process;
    end generate;
  end generate;
  ------------------------------------------------------------------------------
  lRD_WR_DBDIR: process (CFGSPI, SPI_NRD, NCS, INT_NMOT, NWR_E, NRD_RNW) is
  begin
    RD         <= '0';
    NWR_SPI_CE <= '0';
    NWR_INT_CE <= '0';
    NWR_MOT_CE <= '0';
    DBDIR      <= '1';
    if (UseSPI = 1 and CFGSPI = '1') then                            -- SPI-Mode
      RD         <= not(SPI_NRD);
      NWR_SPI_CE <= '1';
      DBDIR      <= '1';
    elsif (NCS = '0') then                                           -- Parallel
      if (INT_NMOT = '0') then                                -- Motorola format
        RD         <= NWR_E and NRD_RNW;
        NWR_MOT_CE <= not(NRD_RNW);
        DBDIR      <= not(NWR_E and NRD_RNW);
      else                                                       -- Intel format
        RD         <= not(NRD_RNW);
        NWR_INT_CE <= '1';
        DBDIR      <= NRD_RNW;
      end if;
    end if;
  end process lRD_WR_DBDIR;
  lNWR_SPI: icgo
    port map (
      C  => SPI_NWR,
      CE => NWR_SPI_CE,
      GC => NWR_SPI
    );
  lNWR_MOT: icgo
    port map (
      C  => nNWR_E,
      CE => NWR_MOT_CE,
      GC => NWR_MOT
    );
  lNWR_INT: icgo
    port map (
      C  => NWR_E,
      CE => NWR_INT_CE,
      GC => NWR_INT
    );
    nNWR_E <= not(NWR_E);
    WR     <= not(NWR_SPI and NWR_MOT and NWR_INT);
  ------------------------------------------------------------------------------
  lSEL_RDATASEL: process (ADRSEL, RDATA1, RDATA6 , RDATA7, RDATA8, RDATA9) is
  begin
    SEL1 <= '0';
    SEL6 <= '0';
    SEL7 <= '0';
    SEL8 <= (others => '0');
    SEL9 <= (others => '0');
    RDATASEL <= (others => 'X');
    if (ADRSEL(7) = '0') then                     -- Block 9, Addresses 0 to 127
      for i in 1 to Channels loop
        if (  conv_integer(unsigned(ADRSEL(5 downto 3)))>=(i-1)*SlavesPerChannel
            and conv_integer(unsigned(ADRSEL(5 downto 3)))<i*SlavesPerChannel
           ) then
          SEL9(i)  <= '1';
          RDATASEL <= RDATA9(i*BusWidth-1 downto (i-1)*BusWidth);
        end if;
      end loop;
    elsif (ADRSEL(7 downto 6) = "10") then      -- Block 6, Addresses 128 to 191
      SEL6     <= '1';
      RDATASEL <= RDATA6;
    elsif (ADRSEL(7 downto 5) = "110") then     -- Block 8, Addresses 192 to 223
      for i in 1 to Channels loop
        if (  conv_integer(unsigned(ADRSEL(4 downto 2)))>=(i-1)*SlavesPerChannel
            and conv_integer(unsigned(ADRSEL(4 downto 2)))<i*SlavesPerChannel
           ) then
          SEL8(i)  <= '1';
          RDATASEL <= RDATA8(i*BusWidth-1 downto (i-1)*BusWidth);
        end if;
      end loop;
    elsif (ADRSEL(7 downto 4) = "1110") then    -- Block 7, Addresses 224 to 239
      SEL7     <= '1';
      RDATASEL <= RDATA7;
    else                                        -- Block 1, Addresses 240 to 255
      SEL1     <= '1';
      RDATASEL <= RDATA1;
    end if;
  end process lSEL_RDATASEL;
  ------------------------------------------------------------------------------
  lADR     : ADR     <= ADRSEL(6 downto 0);
  lADRSEL  : ADRSEL  <= SPI_ADR   when (UseSPI = 1 and CFGSPI = '1') else
                        Q_ADRL    when (AddressBus = 0 or CFGADR = '1') else
                        ADRIN;
  lDBINSEL : DBINSEL <= SPI_WDATA when (UseSPI = 1 and CFGSPI = '1') else
                        DBIN(7 downto 0);
  ------------------------------------------------------------------------------
  lBSEL_DBOUT_WDATA_SPI_RDATA: process (CFGSPI, CFGDB, DBIN, ADRSEL, DBINSEL,
                                        RDATASEL) is
  begin
    WDATA             <= DBIN;
    WDATA(7 downto 0) <= DBINSEL;
    DBOUT             <= RDATASEL;
    SPI_RDATA         <= RDATASEL(7 downto 0);
    BSEL              <= (others => '1');
    case BusWidth is
      when 8 =>                                                -- UsedBuswidth=8
        USED_BUSWIDTH <= e8;
      when 16 =>
        if (    RamWidth<=8
            and (   CFGDB='1'
                 or (UseSPI=1 and CFGSPI='1'))) then           -- UsedBuswidth=8
          USED_BUSWIDTH <= e8;
          WDATA(minimum(BusWidth-1, 15) downto minimum(BusWidth-8, 8)) <=
            DBINSEL;
          if (ADRSEL(0) = '0') then
            BSEL(1 to 2)       <= "10";
          else
            BSEL(1 to 2)       <= "01";
            DBOUT(7 downto 0)  <= RDATASEL(15 downto 8);
            SPI_RDATA          <= RDATASEL(15 downto 8);
          end if;
        else                                                  -- UsedBuswidth=16
          USED_BUSWIDTH <= e16;
        end if;
      when 32 =>
        if (    RamWidth<=8
            and (   (CFGDB='1' and DBIN(16)='1')
                 or (UseSPI=1 and CFGSPI='1'))) then           -- UsedBuswidth=8
          USED_BUSWIDTH <= e8;
          WDATA(minimum(BusWidth-1, 31) downto minimum(BusWidth-8, 24)) <=
            DBINSEL;
          WDATA(minimum(BusWidth-1, 23) downto minimum(BusWidth-8, 16)) <=
            DBINSEL;
          WDATA(minimum(BusWidth-1, 15) downto minimum(BusWidth-8, 8)) <=
            DBINSEL;
          if (ADRSEL(1 downto 0) = "00") then
            BSEL(1 to 4)       <= "1000";
          elsif (ADRSEL(1 downto 0) = "01") then
            BSEL(1 to 4)       <= "0100";
            DBOUT(7 downto 0)  <= RDATASEL(15 downto 8);
            SPI_RDATA          <= RDATASEL(15 downto 8);
          elsif (ADRSEL(1 downto 0) = "10") then
            BSEL(1 to 4)       <= "0010";
            DBOUT(7 downto 0)  <= RDATASEL(23 downto 16);
            SPI_RDATA          <= RDATASEL(23 downto 16);
          else
            BSEL(1 to 4)       <= "0001";
            DBOUT(7 downto 0)  <= RDATASEL(31 downto 24);
            SPI_RDATA          <= RDATASEL(31 downto 24);
          end if;
        elsif (    RamWidth<=16
               and CFGDB='1') then                            -- UsedBuswidth=16
          USED_BUSWIDTH <= e16;
          WDATA(minimum(BusWidth-1, 31) downto minimum(BusWidth-8, 24)) <=
            DBIN(15 downto 8);
          WDATA(minimum(BusWidth-1, 23) downto minimum(BusWidth-8, 16)) <=
            DBINSEL;
          if (ADRSEL(1) = '0') then
            BSEL(1 to 4)       <= "1100";
          else
            BSEL(1 to 4)       <= "0011";
            DBOUT(minimum(BusWidth-1, 15) downto minimum(BusWidth-8, 0)) <=
              RDATASEL(31 downto 16);
          end if;
        else                                                  -- UsedBuswidth=32
          USED_BUSWIDTH <= e32;
        end if;
      when others =>
        report "Error in BusWidth"
          severity failure;
    end case;
  end process lBSEL_DBOUT_WDATA_SPI_RDATA;
  ------------------------------------------------------------------------------
end syn;
