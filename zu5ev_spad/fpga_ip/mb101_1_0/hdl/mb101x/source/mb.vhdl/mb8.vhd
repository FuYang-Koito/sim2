--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB8
-- Title     : CfgSensor
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
-- - 010706 Zuweisung DBO8 <= CFGSENSOR2 falsch.
-- Y  Sz : MultiCycleDaten entfernt
-- X  Sz : UseTristate und UseLatch durch UseSyncIf ersetzt
-- -----------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mb8 is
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
-- synopsys translate_off
begin
  assert (BusWidth = 8 or BusWidth = 16 or BusWidth = 32)
    report "BusWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
-- synopsys translate_on
end mb8;

library ieee;
use ieee.std_logic_arith.all;
library mb;
use mb.mb.ld;
use mb.mb.tInteger_vector;

architecture syn of mb8 is
  function getAddressRange(
    SlavesPerChannel : integer;
    BusWidth : integer
  ) return tInteger_vector is
    variable vRESULT : tInteger_vector(1 downto 0);
    alias aLow       : integer is vRESULT(0);
    alias aHigh      : integer is vRESULT(1);
  begin
    aLow  := ld(BusWidth / 8);
    aHigh := 1 + ld(SlavesPerChannel);
    return vRESULT;
  end function getAddressRange;
  ------------------------------------------------------------------------------
  constant cAddressRange : tInteger_vector(1 downto 0) :=
    getAddressRange(SlavesPerChannel, BusWidth);
  type tConfig is array (natural range <>) of std_logic_vector(7 downto 0);
  signal Q_CONFIG : tConfig(SlavesPerChannel*4-1 downto 0);
  signal NWRSTB   : std_logic;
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
  lQ_CONFIG: process (NWRSTB, NRES) is
    variable vADR : integer range 0 to SlavesPerChannel*4-1;
  begin
    if (NRES = '0') then
      Q_CONFIG <= (others => (others => '0'));
    elsif (rising_edge(NWRSTB)) then
      if (SEL8 = '1' and (WR = '1' or UseSyncIf = 0)) then
        vADR :=
          conv_integer(unsigned(ADR(cAddressRange(1) downto cAddressRange(0))));
        case BusWidth is
          when 8 =>
            if (BSEL(1) = '1') then
              Q_CONFIG(vADR) <= WDATA;
            end if;
          when 16 =>
            if (BSEL(1) = '1') then
              Q_CONFIG(2*vADR) <= WDATA(7 downto 0);
            end if;
            if (BSEL(2) = '1') then
              Q_CONFIG(2*vADR+1) <= WDATA(15 downto 8);
            end if;
          when 32 =>
            if (BSEL(1) = '1') then
              Q_CONFIG(4*vADR) <= WDATA(7 downto 0);
            end if;
            if (BSEL(2) = '1') then
              Q_CONFIG(4*vADR+1) <= WDATA(15 downto 8);
            end if;
            if (BSEL(3) = '1') then
              Q_CONFIG(4*vADR+2) <= WDATA(23 downto 16);
            end if;
            if (BSEL(4) = '1') then
              Q_CONFIG(4*vADR+3) <= WDATA(31 downto 24);
            end if;
          when others =>
            report "BusWidth wrong!"
              severity failure;
        end case;
      end if;
    end if;
  end process lQ_CONFIG;
  ----------------------------------------------------------------------------
  lRDATA8: process (RD, SEL8, Q_CONFIG, ADR) is
    variable vADR : integer range 0 to SlavesPerChannel*4-1;
  begin
    RDATA8 <= (others => 'X');
    if (SEL8 = '1' and RD = '1') then
      vADR :=
          conv_integer(unsigned(ADR(cAddressRange(1) downto cAddressRange(0))));
      case BusWidth is
        when 8 =>
          RDATA8 <= Q_CONFIG(vADR);
        when 16 =>
          RDATA8 <= Q_CONFIG(2*vADR+1) & Q_CONFIG(2*vADR);
        when 32 =>
          RDATA8 <=   Q_CONFIG(4*vADR+3) & Q_CONFIG(4*vADR+2)
                    & Q_CONFIG(4*vADR+1) & Q_CONFIG(4*vADR);
        when others =>
          report "BusWidth wrong!"
            severity failure;
      end case;
    end if;
  end process lRDATA8;
  ------------------------------------------------------------------------------
  G801 : for i in Q_CONFIG'range generate
    lCFGS : CFG(i*8+7 downto i*8) <= Q_CONFIG(i);
  end generate;
  ------------------------------------------------------------------------------
end syn;
