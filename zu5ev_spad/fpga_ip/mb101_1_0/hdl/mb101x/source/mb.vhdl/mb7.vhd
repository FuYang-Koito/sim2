-- We modified the part that sets `Q_CONFIG` to be compatible with Vivado.
--
--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB7
-- Title     : Q_CONFIG
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mb7 is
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
  assert (Revision >= 0 and Revision <= 255)
    report "Revision wrong - allowed only 0..255!"
    severity failure;
  assert (Version >= 0 and Version <= 255)
    report "Version wrong - allowed only 0..255!"
    severity failure;
-- synopsys translate_on
end mb7;

library ieee;
use ieee.std_logic_arith.all;

architecture syn of mb7 is
  type tConfig is array (natural range <>) of std_logic_vector(7 downto 0);
  -- Vivado doesn't like procedural and constant assignments in the same block.
  -- The writing is moved into the rw variable.
  signal Q_CONFIG, Q_CONFIG_RW : tConfig(15 downto 0);
  signal NWRSTB                : std_logic;
begin
  ------------------------------------------------------------------------------
  lNWRSTB: process (WR, CLK) is
  begin
    if (UseSyncIf = 0) then
      NWRSTB <= not(WR);
    else
      NWRSTB <= CLK;
    end if;
  end process lNWRSTB;
  ------------------------------------------------------------------------------
  -- Below, the variable name `Q_CONFIG` was changed to `Q_CONFIG_RW`.
  lQ_CONFIG_RW: process (NRES, NWRSTB) is
    variable vADR : integer range 0 to 15;
  begin
    if (NRES = '0') then
      Q_CONFIG_RW <= (others => (others => '0'));
    elsif (rising_edge(NWRSTB)) then
      if (SEL7 = '1' and (WR = '1' or UseSyncIf = 0)) then
        case BusWidth is
          when 8 =>
            vADR := conv_integer(unsigned(ADR(3 downto 0)));
            if (BSEL(1) = '1') then
              Q_CONFIG_RW(vADR) <= WDATA;
            end if;
          when 16 =>
            vADR := conv_integer(unsigned(ADR(3 downto 1)));
            if (BSEL(1) = '1') then
              Q_CONFIG_RW(2*vADR) <= WDATA(7 downto 0);
            end if;
            if (BSEL(2) = '1') then
              Q_CONFIG_RW(2*vADR+1) <= WDATA(15 downto 8);
            end if;
          when 32 =>
            vADR := conv_integer(unsigned(ADR(3 downto 2)));
            if (BSEL(1) = '1') then
              Q_CONFIG_RW(4*vADR) <= WDATA(7 downto 0);
            end if;
            if (BSEL(2) = '1') then
              Q_CONFIG_RW(4*vADR+1) <= WDATA(15 downto 8);
            end if;
            if (BSEL(3) = '1') then
              Q_CONFIG_RW(4*vADR+2) <= WDATA(23 downto 16);
            end if;
            if (BSEL(4) = '1') then
              Q_CONFIG_RW(4*vADR+3) <= WDATA(31 downto 24);
            end if;
          when others =>
            report "BusWidth wrong!"
              severity failure;
        end case;
      end if;
    end if;
  end process lQ_CONFIG_RW;
  lQ_CONFIG: process(all) is
  begin
    Q_CONFIG <= Q_CONFIG_RW;
    -- ROM
    Q_CONFIG(10) <= std_logic_vector(conv_unsigned(Revision, 8));
    Q_CONFIG(11) <= std_logic_vector(conv_unsigned(Version, 8));
    -- SLAVELOC
    Q_CONFIG(12)(0) <= '1';
    for i in 2 to Slaves loop
      if (i > Slaves) then
        Q_CONFIG(12)(i-1) <= '0';
      end if;
    end loop;
    if (SlavesPerChannel = 2) then
      Q_CONFIG(12)(1) <= '0';
      Q_CONFIG(12)(3) <= '0';
      Q_CONFIG(12)(5) <= '0';
      Q_CONFIG(12)(7) <= '0';
    elsif (SlavesPerChannel = 3) then                            -- Channels = 1
      Q_CONFIG(12)(7 downto 1) <= "0000000";
    elsif (SlavesPerChannel = 4) then                         -- Channels = 4, 8
      Q_CONFIG(12)(3 downto 1) <= "000";
      Q_CONFIG(12)(7 downto 5) <= "000";
    elsif (SlavesPerChannel > 4) then                            -- Channels = 1
      Q_CONFIG(12)(7 downto 1) <= "0000000";
    end if;
  end process lQ_CONFIG;
  ----------------------------------------------------------------------------
  lRDATA7: process (RD, SEL7, Q_CONFIG, ADR) is
    variable vADR : integer range 0 to 15;
  begin
    RDATA7 <= (others => 'X');
    if (SEL7 = '1' and RD = '1') then
      case BusWidth is
        when 8 =>
          vADR := conv_integer(unsigned(ADR(3 downto 0)));
          RDATA7 <= Q_CONFIG(vADR);
        when 16 =>
          vADR := conv_integer(unsigned(ADR(3 downto 1)));
          RDATA7 <= Q_CONFIG(2*vADR+1) & Q_CONFIG(2*vADR);
        when 32 =>
          vADR := conv_integer(unsigned(ADR(3 downto 2)));
          RDATA7 <= Q_CONFIG(4*vADR+3) & Q_CONFIG(4*vADR+2)
                    & Q_CONFIG(4*vADR+1) & Q_CONFIG(4*vADR);
        when others =>
          report "BusWidth wrong!"
            severity failure;
      end case;
    end if;
  end process lRDATA7;
  ------------------------------------------------------------------------------
  lWNR        : WNR        <= Q_CONFIG(2)(7);
  lREGADR     : REGADR     <= Q_CONFIG(2)(6 downto 0);
  lREGNUM     : REGNUM     <= Q_CONFIG(3)(5 downto 0);
  lREGVER     : REGVER     <= Q_CONFIG(5)(6);
  lMSEL       : MSEL       <= Q_CONFIG(5)(7);
  lSLAVEID    : SLAVEID    <= Q_CONFIG(5)(5 downto 3);
  lENMO       : ENMO       <= Q_CONFIG(5)(1);
  lHOLDCDM    : HOLDCDM    <= Q_CONFIG(5)(0);
  lFREQ       : FREQ       <= Q_CONFIG(6);
  lSINGLEBANK : SINGLEBANK <= Q_CONFIG(7)(0);
  lNOCRC      : NOCRC      <= Q_CONFIG(7)(1);
  lFREQAGS    : FREQAGS    <= Q_CONFIG(8);
  lBUSYSCOUNT : BUSYSCOUNT <= Q_CONFIG(9);
  ------------------------------------------------------------------------------
  P701: process (Q_CONFIG) is
    variable vSET_CHSEL : boolean;
  begin
    vSET_CHSEL := false;
    for i in 1 to Channels loop
      SLAVELOC(i) <= Q_CONFIG(12)((i-1)*SlavesPerChannel);
      CHSEL(i)  <= Q_CONFIG(4)(i-1);
      if (Q_CONFIG(4)(i-1) = '1') then
        vSET_CHSEL := true;
      end if;
      if (i <= 4) then
        CFGCH1(i) <= Q_CONFIG(13)(i*2-2); -- BISSMOD
        CFGCH2(i) <= Q_CONFIG(13)(i*2-1); -- SELSSI
      else
        CFGCH1(i) <= Q_CONFIG(14)(i*2-10); -- BISSMOD
        CFGCH2(i) <= Q_CONFIG(14)(i*2-9);  -- SELSSI
      end if;
    end loop;
    if (not(vSET_CHSEL)) then
      CHSEL(1) <= '1';
    end if;
    for i in 1 to Slaves loop
      ACTnSENS(i) <= Q_CONFIG(15)(i-1);
    end loop;
  end process p701;
end syn;
