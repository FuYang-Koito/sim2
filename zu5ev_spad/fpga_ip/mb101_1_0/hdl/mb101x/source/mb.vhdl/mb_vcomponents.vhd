--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB4
-- Title     : uC-Interface Logik
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
package mb_vcomponents is

component mb0 is
  generic (
    -- Interface ---------------------------------------------------------------
    BusWidth   : integer := 8;                            -- BusWidth of DataBus
    Slaves     : integer := 8;                               -- Number of Slaves
    Channels   : integer := 8;                             -- Number of Channels
    AddressBus : integer := 1;   -- AddressBus (2=Bus, 1=Bus and Latch, 0=Latch)
    UseSyncIf  : integer := 0;
    UseSPI     : integer := 1;    -- Serial Interface (1=present, 0=not present)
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
end component;

component mb1 is
  generic (
    BusWidth      : integer := 32;
    Slaves        : integer := 8;
    Channels      : integer := 8;
    UseSyncIf     : integer := 0;
    NumRegs       : integer := 64;
    RamWidth      : integer := 8;
    BankCount     : integer := 2;
    BusyCountLen  : integer := 12;
    BusySCountLen : integer := 8;
    ClkdivSensLen : integer := 5;                 -- Teiler bis (1 oder 10) * 32
    ClkdivAgsLen  : integer := 8;            -- Teiler bis (10 oder 312.5) * 256
    ClkdivRegLen  : integer := 7;                              -- Teiler bis 256
    UseReg245     : integer := 1
  );
  port (
    NRES    : in std_logic;
    CLK     : in std_logic;
    TE      : in std_logic;
    RESERVE : out std_logic_vector(3 downto 0);
    -- Internal bus ------------------------------------------------------------
    RD     : in  std_logic;                                              -- Read
    WR     : in  std_logic;                                             -- Write
    BSEL   : in  std_logic_vector(1 to 4);  -- Byteselect for 16-/ 32-Bit access
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);     -- Write data to mb1
    ADR    : in  std_logic_vector(3 downto 0);               -- Adressbus intern
    SEL1   : in  std_logic;                                        -- Select mb1
    RDATA1 : out std_logic_vector(BusWidth-1 downto 0);    -- Read data from mb1
    -- Control ram access ------------------------------------------------------
    MANUC : out std_logic;
    WRR   : out std_logic;
    ADRR  : out std_logic_vector(5 downto 0);
    DINR  : out std_logic_vector(7 downto 0);
    DOUTR : in  std_logic_vector(7 downto 0);
    -- Frame-Control -----------------------------------------------------------
    FRAME    : out std_logic;
    PHASE    : out std_logic;
    RECEIVE  : out std_logic;
    SEND     : out std_logic;
    INIT     : out std_logic;
    BANKSELS : out std_logic;
    ENDSALL  : in  std_logic;                  -- Sensordatenuebertragung fertig
    COKS     : in  std_logic;                            -- SD-CRC-Check korrekt
    VALIDS   : in  std_logic_vector(1 to Slaves);                  -- SD-gueltig
    CDS      : in  std_logic_vector(1 to Channels);                  -- CDS-Bits
    -- Channel-Select ----------------------------------------------------------
    D_MASEL    : out std_logic;                       -- MA for selected channel
    D_MAOTHERS : out std_logic;                    -- MA for unselected channels
    CDMSEL     : out std_logic;                      -- CDM for selected channel
    CDMOTHERS  : out std_logic;                   -- CDM for unselected channels
    MOCTRL     : out std_logic;
    ENCLK_MA   : out std_logic;
    SAMPLE     : out std_logic_vector(3 downto 0);
    SLSEL      : in  std_logic;      -- SL vom selektierten Kanal (Registermode)
    SLALL      : in  std_logic_vector(1 downto 0);      -- Und/Oder benutzter SL
    CDSSEL     : in  std_logic;     -- CDS vom selektierten Kanal (Registermode)
    RECCDSALL  : in  std_logic;              -- RECCDS von selektierten Kanaelen
    SSISEL     : in  std_logic;                    -- selektierter Kanal ist SSI
    -- Config ------------------------------------------------------------------
    WNR        : in  std_logic;
    REGADR     : in  std_logic_vector(6 downto 0);
    REGNUM     : in  std_logic_vector(5 downto 0);
    REGVER     : in  std_logic;
    MSEL       : in  std_logic;        -- Auswahl Registerzugriff(1), Befehl (0)
    SLAVEID    : in  std_logic_vector(2 downto 0);
    HOLDCDM    : in  std_logic;           -- CDM bis zum naechsten Zyklus halten
    FREQ       : in  std_logic_vector(7 downto 0);
    FREQAGS    : in  std_logic_vector(7 downto 0);
    BUSYSCOUNT : in  std_logic_vector(7 downto 0);        -- Startbitverzogerung
    SINGLEBANK : in  std_logic;
    -- Ports -------------------------------------------------------------------
    GETSENS : in  std_logic;
    EOT     : out std_logic;
    NER_I   : in  std_logic;
    NER_O   : out std_logic;
    SL      : in  std_logic_vector(1 to Channels)
  );
end component;

component mb2 is
  generic(
    RamWidth         : integer := 8;
    SlavesPerChannel : integer := 1;
    CrcRegLength     : integer := 16;
    UseCrcStartvalue : integer := 1
  );
  port (
    NRES : in std_logic;                                    -- Reset (low aktiv)
    CLK  : in std_logic;                                                 -- Takt
    -- Frame-Control -----------------------------------------------------------
    INIT    : in std_logic;
    PHASE   : in std_logic;
    RECEIVE : in std_logic;                                  -- Receiving active
    SEND    : in std_logic;                                    -- Sending active
    VALIDS  : out std_logic_vector(1 to SlavesPerChannel);
    ENDSALL : out std_logic;                               -- Sensordaten fertig
    FINISH  : out std_logic;                               -- MB2STATE = sFinish
    ENDSI   : in  std_logic;                 -- SensorDaten beendet (Vorgaenger)
    ENDSO   : out std_logic;                               -- Sensordaten fertig
    ENDAI   : in  std_logic;
    ENDAO   : out std_logic;                               -- Sensordaten fertig
    COKSI   : in  std_logic;            -- CRC-Check SensorDaten OK (Vorgaenger)
    COKSO   : out std_logic;                         -- CRC-Check SensorDaten OK
    ENCLKS  : in std_logic;
    ENCLKA  : in std_logic;
    -- Channels-Select ---------------------------------------------------------
    CDS      : out std_logic;                                -- RegisterDatenbit
    MOS      : out std_logic;
    RECCDS   : out std_logic;                                   -- CDS empfangen
    SLSAMPLE : in  std_logic_vector(3 downto 0);               -- Output 2.latch
    SLSSI    : in  std_logic;                                  -- Sample for SSI
    -- Ram-Access --------------------------------------------------------------
    DINS     : out std_logic_vector(RamWidth-1 downto 0);          -- Sensordata
    DOUTS    : in  std_logic_vector(RamWidth-1 downto 0);        -- Actuatordata
    WRS      : out std_logic;                            -- Speicher beschreiben
    ADRS     : out std_logic_vector(5 downto 0);     -- Bitauswahl Datenspeicher
    -- Config ------------------------------------------------------------------
    SLAVELOC : in  std_logic;                         -- 1: Slave ist Firstslave
    ACTnSENS : in  std_logic_vector(1 to SlavesPerChannel);
    BISSMOD  : in  std_logic;                             -- BiSS-Model 0=B, 1=C
    SELSSI   : in  std_logic;                  -- Select SSI-Modus 0=BiSS, 1=SSI
    NOCRC    : in  std_logic;                  -- CRC not stored in process data
    CFG      : in  std_logic_vector(SlavesPerChannel*32-1 downto 0);   -- Config
    -- Not in the original IP --------------------------------------------------
    -- Data from the first slave.  It does not include the CRC.  It is shifted
    -- down by 2 bits to exclude the error and warning bits.
    first_slave_data       : out std_logic_vector(31 downto 0);
    -- This signal is high for 1 clock every time the CRC check passes.
    first_slave_data_valid : out std_logic
  );
end component;

component mb4 is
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
    TE   : in std_logic;                                           -- TestEnable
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
end component;

component mb5 is
  generic (
    Slaves   : integer := 2;
    Channels : integer := 1
  );
  port (
    NRES : in std_logic;
    CLK  : in std_logic;
    NCLK : in std_logic;
    TE   : in  std_logic;                                          -- TestEnable
    -- Configuration -----------------------------------------------------------
    FREQ0    : in std_logic;
    ENMO     : in std_logic;                                    -- Enable for MO
    CHSEL    : in std_logic_vector(1 to Channels);             -- Channel-Select
    SLAVELOC : in std_logic_vector(1 to Channels); -- Mapping slaves to channels
    CFGCH1   : in std_logic_vector(1 to Channels);             -- Config channel
    CFGCH2   : in std_logic_vector(1 to Channels);             -- Config channel
    -- Frame-Control -----------------------------------------------------------
    RECEIVE    : in  std_logic;
    D_MASEL    : in  std_logic;                       -- MA for selected channel
    D_MAOTHERS : in  std_logic;                    -- MA for unselected channels
    CDMSEL     : in  std_logic;                      -- CDM for selected channel
    CDMOTHERS  : in  std_logic;                   -- CDM for unselected channels
    MOCTRL     : in  std_logic;                 -- MO-Control from Frame-Control
    ENCLK_MA   : in  std_logic;
    SAMPLE     : in  std_logic_vector(3 downto 0);
    ENCLKS     : out std_logic;          -- Clockenable for receiving sensrodata
    ENCLKA     : out std_logic;          -- Clockenable for sending actuatordata
    ----------------------------------------------------------------------------
    CDS       : in  std_logic_vector(1 to Channels);       -- Control Data Slave
    MOS       : in  std_logic_vector(1 to Channels);              -- MO from MB2
    RECCDS    : in  std_logic_vector(1 to Channels);          -- RECCDS from MB2
    FINISH    : in  std_logic_vector(1 to Channels);       -- MB2STATE = sFinish
    SLSAMPLE  : out std_logic_vector(Channels*4-1 downto 0);   -- Output 2.latch
    BISSMOD   : out std_logic_vector(1 to Channels);      -- BiSS-Model 0=B, 1=C
    SELSSI    : out std_logic_vector(1 to Channels);            -- 0=BiSS, 1=SSI
    SLSSI     : out std_logic_vector(1 to Channels);           -- Sample for SSI
    SLSEL     : out std_logic;                       -- SL from selected channel
    SLALL     : out std_logic_vector(1 downto 0);       -- And/Or of all used SL
    CDSSEL    : out std_logic;                      -- CDS from selected channel
    RECCDSALL : out std_logic;                   -- RECCDS from selected channel
    -- BiSS-Ports --------------------------------------------------------------
    MA : out std_logic_vector(1 to Channels);                       -- MA extern
    MO : out std_logic_vector(1 to Channels);                       -- MO extern
    SL : in  std_logic_vector(1 to Channels)                        -- SL extern
  );
end component;

component mb6 is
  generic(
    BusWidth   : integer := 8;
    UseSyncIf  : integer := 0;
    RamWidth   : integer := 8;
    NumRegs    : integer := 64
  );
  port(
    NRES : in std_logic;
    CLK  : in std_logic;
    -- Internal bus ------------------------------------------------------------
    RD     : in  std_logic;                                              -- Read
    WR     : in  std_logic;                                             -- Write
    BSEL   : in  std_logic_vector(1 to 4);  -- Byteselect for 16-/ 32-Bit access
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);     -- Write data to mb6
    ADR    : in  std_logic_vector(5 downto 0);               -- Adressbus intern
    SEL6   : in  std_logic;                                        -- Select mb6
    RDATA6 : out std_logic_vector(BusWidth-1 downto 0);    -- Read data from mb6
    -- Control ram access ------------------------------------------------------
    DOUTR : out std_logic_vector(7 downto 0);
    DINR  : in  std_logic_vector(7 downto 0);
    WRR   : in  std_logic;
    ADRR  : in  std_logic_vector(5 downto 0);
    MANUC : in  std_logic
  );
end component;

component mb7 is
  generic(
    BusWidth         : integer := 8;
    UseSyncIf        : integer := 0;
    RamWidth         : integer := 8;
    Slaves           : integer := 8;
    Channels         : integer := 8;
    SlavesPerChannel : integer := 1;
    Revision         : integer := 1;
    Version          : integer := 128
  );
  port(
    NRES : in std_logic;
    CLK  : in std_logic;
    -- Internal bus ------------------------------------------------------------
    RD     : in  std_logic;                                              -- Read
    WR     : in  std_logic;                                             -- Write
    BSEL   : in  std_logic_vector(1 to 4);  -- Byteselect for 16-/ 32-Bit access
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);      -- Write data to mb
    ADR    : in  std_logic_vector(3 downto 0);               -- Adressbus intern
    SEL7   : in  std_logic;                                        -- Select mb7
    RDATA7 : out std_logic_vector(BusWidth-1 downto 0);    -- Read data from mb7
    -- Config data -------------------------------------------------------------
    WNR        : out std_logic;      -- Umschaltung Lesen, Schreiben im Regmodus
    REGADR     : out std_logic_vector(6 downto 0);            -- Registeradresse
    REGNUM     : out std_logic_vector(5 downto 0);     -- Anzahl Registerzugriff
    REGVER     : out std_logic;                 -- Version Registerzugriff (1=C)
    MSEL       : out std_logic;        -- Auswahl Registerzugriff(1), Befehl (0)
    SLAVEID    : out std_logic_vector(2 downto 0);    -- SlaveID Registerzugriff
    HOLDCDM    : out std_logic;           -- CDM bis zum naechsten Zyklus halten
    FREQ       : out std_logic_vector(7 downto 0);        -- SensordatenFrequenz
    FREQAGS    : out std_logic_vector(7 downto 0);             -- Zyklusfrequenz
    BUSYSCOUNT : out std_logic_vector(7 downto 0);        -- Startbitverzogerung
    SINGLEBANK : out std_logic;                              -- Use on bank only
    NOCRC      : out std_logic;                -- CRC not stored in process data
    ENMO       : out std_logic;                                 -- Enable for MO
    CHSEL      : out std_logic_vector(1 to Channels);            -- Kanalauswahl
    SLAVELOC   : out std_logic_vector(1 to Channels);    -- Kanalzuordnung Slave
    CFGCH1     : out std_logic_vector(1 to Channels);          -- Config channel
    CFGCH2     : out std_logic_vector(1 to Channels);          -- Config channel
    ACTnSENS   : out std_logic_vector(1 to Slaves)     -- Select Actuator/Sensor
  );
end component;

component mb8 is
  generic (
    BusWidth         : integer := 32;
    UseSyncIf        : integer := 0;
    RamWidth         : integer := 8;
    SlavesPerChannel : integer := 1
  );
  port (
    NRES : in std_logic;                                             -- NotRESet
    CLK  : in std_logic;                                                -- CLocK
    -- Internal bus ------------------------------------------------------------
    RD     : in  std_logic;                                              -- Read
    WR     : in  std_logic;                                             -- Write
    BSEL   : in  std_logic_vector(1 to 4);  -- Byteselect for 16-/ 32-Bit access
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);   -- Write data uc -> mb
    ADR    : in  std_logic_vector(4 downto 0);               -- Adressbus intern
    SEL8   : in  std_logic;                                        -- Select mb8
    RDATA8 : out std_logic_vector(BusWidth-1 downto 0);   -- Read data mb8 -> uc
    -- Config data -------------------------------------------------------------
    CFG     : out std_logic_vector(SlavesPerChannel*32-1 downto 0)     -- Config
  );
end component;

component mb9 is
  generic(
    BusWidth               : integer := 8;
    UseSyncIf              : integer := 0;
    RamWidth               : integer := 8;
    BankCount              : integer := 2;
    SlavesPerChannel       : integer := 1;
    UseRegisteredRamInputs : integer := 1
  );
  port(
    NRES : in std_logic;                                             -- NotRESet
    CLK  : in std_logic;                                                -- CLocK
    -- Internal bus ------------------------------------------------------------
    RD     : in  std_logic;                                              -- Read
    WR     : in  std_logic;                                             -- Write
    BSEL   : in  std_logic_vector(1 to 4);  -- Byteselect for 16-/ 32-Bit access
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);   -- Write data uc -> mb
    ADR    : in  std_logic_vector(5 downto 0);               -- Adressbus intern
    SEL9   : in  std_logic;                                        -- Select mb9
    RDATA9 : out std_logic_vector(BusWidth-1 downto 0);   -- Read data mb9 -> uc
    -- Master ram access -------------------------------------------------------
    WRS    : in  std_logic;
    ADRS   : in  std_logic_vector(5 downto 0);
    DINS   : in  std_logic_vector(RamWidth-1 downto 0);
    DOUTS  : out std_logic_vector(RamWidth-1 downto 0);
    -- Control -----------------------------------------------------------------
    BANKSEL : in std_logic
  );
end component;

component mbz101 is
  generic (
    UseRegAB : integer := 1;
    UseRegC : integer := 1;
    ClkdivRegLen : integer := 7;                          -- 0 : nicht vorhanden
    RegCountLen : integer := 6;                                  -- Mindestens 1
    BusyCountLen : integer := 12                          -- 0 : nicht vorhanden
  );
  port (
    CLK     : in std_logic;                                       -- Systemtakt
    NRES    : in std_logic;                                      -- Systemreset
    WNR      : in std_logic;                    -- Datenrichtung Registerzugriff
    REGADR   : in std_logic_vector(6 downto 0);       -- Adresse Registerzugriff
    REGNUM   : in std_logic_vector(RegCountLen-1 downto 0);    -- Byteanzahl Reg
    REGVER   : in std_logic;         -- Modusauswahl Registerzugriff (0=A,B 1=C)
    MSEL     : in std_logic;           -- Auswahl Registerzugriff(1), Befehl (0)
    SLAVEID  : in std_logic_vector(2 downto 0);     -- SlaveID (Position im Bus)
    SLSELR   : in std_logic;                        -- SL vom selektierten Kanal
    REGSEL   : in std_logic;               -- Registerbit vom selektierten Kanal
    EXECREG  : in std_logic;                      -- Instruction Registerzugriff
    INITREG  : in std_logic;                              -- Instruction Abbruch
    DISCHECK : in std_logic;   -- keine Check von REGSEL (reduziertes Protokoll)
    Q_MA     : in std_logic;                                      -- MA-Leistung
    NEXTMA   : in std_logic;                                  -- DIVREG erhoehen
    NEXTBITC : in std_logic;                    -- naechstes Regsiterbit Model C
    DOUTR    : in std_logic_vector(7 downto 0);           -- Ausgang Registerram
    FREQR    : in std_logic_vector(2 downto 0);    -- Einstellung Frequenzteiler
    MAREG    : out std_logic;                      -- Mastersignal Registermodus
    NDELAYERR: out std_logic;        -- Delay zu lang (verschiedene Anwendungen)
    NREGERR  : out std_logic;                       -- Fehler im Registerzugriff
    REGEND   : out std_logic;                   -- Registerkommunikation beendet
    D_REGEND : out std_logic;              -- Registerkommunikation wird beendet
    REGBYTES : out std_logic_vector(RegCountLen-1 downto 0);  -- richtig Uebertr
    PROCREG  : out std_logic;                     -- Registerkommunikation aktiv
    DINR     : out std_logic_vector(7 downto 0);          -- Eingang Registerram
    WRR      : out std_logic;                       -- Schreibsignal Registerram
    ADRR     : out std_logic_vector(RegCountLen-1 downto 0)  -- Adr Registerram
 );
end component;

component mbz201 is
  port (
    NRES    : in std_logic; -- Reset
    CLK     : in std_logic; -- Systemtakt
    CRCS     : in std_logic; -- Dateneingang
    CLKS     : in std_logic; -- Takt fuer CRC-Schieberegister SensorDaten
    NRESS    : in std_logic; -- Reset fuer CRC-Schieberegister SensorDaten
    CRCPOLYS : in std_logic_vector(6 downto 0); -- CRC-Polynom Sensordaten
    CRCLENS  : in integer range 6 downto 0;
    CRCOKS   : out std_logic -- CRCREGS=0
  );
end component;

component mbz402 is
  port(
    NRES  : in  std_logic;                                           -- NotRESet
    TE    : in  std_logic;                                         -- TestEnable
    NCS   : in  std_logic;                         -- SPI-Aktivierung (lo activ)
    SCK   : in  std_logic;                                     -- SPI-Takt (SCK)
    MOSI  : in  std_logic;                                  -- SPI-Eingangsdaten
    RDATA : in  std_logic_vector(7 downto 0);                       -- Lesedaten
    MISO  : out std_logic;                                  -- SPI-Ausgangsdaten
    NOE   : out std_logic;                             -- Enable Ausgangstreiber
    NRD   : out std_logic;                                    -- Read (lo aktiv)
    NWR   : out std_logic;                                   -- Write (lo aktiv)
    ADR   : out std_logic_vector(7 downto 0);                -- Adressbus intern
    WDATA : out std_logic_vector(7 downto 0)                     -- Schreibdaten
  );
end component;

component mbz501 is
  port (
    NRES : in std_logic;
    CLK  : in std_logic;
    NCLK : in std_logic;
    TE   : in std_logic;                                           -- TestEnable
    -- Configuration -----------------------------------------------------------
    ENMO  : in std_logic;                                       -- Enable for MO
    FREQ0 : in std_logic;                              -- odd freuquncy division
    -- Frame-Control -----------------------------------------------------------
    RECEIVE    : in  std_logic;
    ENCLK_MA   : in  std_logic;
    SAMPLE     : in  std_logic_vector(3 downto 0);          -- four samplepoints
    D_MASEL    : in  std_logic;                       -- MA for selected channel
    D_MAOTHERS : in  std_logic;                    -- MA for unselected channels
    CDMSEL     : in  std_logic;                      -- CDM for selected channel
    CDMOTHERS  : in  std_logic;                   -- CDM for unselected channels
    D_MO       : in  std_logic;                              -- Input of D latch
    FINISH2    : in  std_logic;                            -- MB2STATE = sFinish
    CHSEL      : in  std_logic; -- Channel is selected for control communication
    SL2        : out std_logic_vector(3 downto 0);         -- output of 2. latch
    SLSSI      : out std_logic;                                -- Sample for SSI
    -- BiSS-Ports --------------------------------------------------------------
    MA : out std_logic;                                             -- MA extern
    MO : out std_logic;                                             -- MO extern
    SL : in  std_logic                                              -- SL extern
  );
end component;

component ram is
  generic(
    gRamWidth                : integer;
    gRamDepth                : integer;
    gAddressWidth            : integer;
    gUseRegisteredRamInputs  : integer := 0;
    gUseRegisteredRamOutputs : integer := 0
  );
  port(
    CLK   : in  std_logic;
    NRES  : in  std_logic;
    SEL   : in  std_logic;                                         -- Select ram
    RD    : in  std_logic;                                               -- Read
    WR    : in  std_logic;                                              -- Write
    ADR   : in  std_logic_vector(gAddressWidth-1 downto 0);        -- Adressbits
    WDATA : in  std_logic_vector(gRamWidth-1 downto 0);     -- Write data to ram
    RDATA : out std_logic_vector(gRamWidth-1 downto 0)     -- Read data from ram
  );
end component;

end mb_vcomponents;
