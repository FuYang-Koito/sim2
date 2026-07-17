--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB6
-- Title     : RegDat
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz : Ram aus BiSS-Library verwendet
--         neu: generic UseLatch
--         neu: generic UseTristate
--         ver�ndert: Ein Ram fuer BusWidth=32 oder 16.
--                    Extern 8- und intern 32-Bit Bus nicht mehr moeglich
-- X  Sz : UseTristate und UseLatch durch UseSyncIf ersetzt
-- X  Sz : BSEL fuer BusWidth=32 und RamWidth=16 korrigiert
-- X  Sz 150803 : Int. Zugriff auf Registerdatenram fuer BusWidth>8 korrigiert.
-- -----------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mb6 is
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
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);      -- Write data to mb
    ADR    : in  std_logic_vector(5 downto 0);               -- Adressbus intern
    SEL6   : in  std_logic;                                        -- Select mb6
    RDATA6 : out std_logic_vector(BusWidth-1 downto 0);    -- Read data from mb6
    -- Master ram access -------------------------------------------------------
    DOUTR : out std_logic_vector(7 downto 0);
    DINR  : in  std_logic_vector(7 downto 0);
    WRR   : in  std_logic;
    ADRR  : in  std_logic_vector(5 downto 0);
    -- Control -----------------------------------------------------------------
    MANUC : in  std_logic
  );
-- synopsys translate_off
begin
  assert (BusWidth = 8 or BusWidth = 16 or BusWidth = 32)
    report "BusWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (UseSyncIf = 0 or UseSyncIf = 1)
    report "UseSyncIf wrong - allowed only 0 and 1!"
    severity failure;
  assert (RamWidth = 8 or RamWidth = 16 or RamWidth = 32)
    report "RamWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (RamWidth <= BusWidth)
    report "RamWidth wrong - RamWidth must not be greater BusWidth!"
    severity failure;
  assert (NumRegs >= 1 and NumRegs <= 64)
    report "NumRegs wrong - allowed only 1 to 64!"
    severity failure;
  assert (NumRegs mod (RamWidth / 8) = 0)
    report "NumRegs wrong - NumWidth must be multiple of RamWidth/8!"
    severity failure;
-- synopsys translate_on
end mb6;

library mb;
use mb.mb.tInteger_vector;
use mb.mb.minimum;
use mb.mb.ld;
use mb.mb_vcomponents.ram;

architecture syn of mb6 is
  ------------------------------------------------------------------------------
  function getAddressRange(BusWidth, NumRegs : integer) return
                                                              tInteger_vector is
    variable vRESULT : tInteger_vector(1 downto 0);
    alias aLow : integer is vRESULT(0);
    alias aHigh : integer is vRESULT(1);
  begin
    aLow  := ld(BusWidth / 8);
    aHigh := ld(NumRegs) - 1;
    if (aHigh<aLow) then
      aHigh := aLow;
    end if;
    --report "AddressRange: ("&integer'image(aHigh)&":"&integer'image(aLow)&")";
    return vRESULT;
  end function getAddressRange;
  function getRamDepth(BusWidth, NumRegs : integer) return natural is
    variable vRamDepth : natural;
  begin
    vRamDepth := NumRegs / (BusWidth / 8);
    if (vRamDepth * (BusWidth / 8) < NumRegs) then
      vRamDepth := vRamDepth + 1;
    end if;
    --report "RamDepth: "&integer'image(vRamDepth);
    return vRamDepth;
  end function getRamDepth;
  ------------------------------------------------------------------------------
  constant cAddressRange : tInteger_vector(1 downto 0) :=
    getAddressRange(BusWidth, NumRegs);
  constant cRamDepth : natural := getRamDepth(BusWidth, NumRegs);
  ------------------------------------------------------------------------------
  signal CLK_RAM   : std_logic;                                 -- Clock for RAM
  signal Q_MANUC   : std_logic;
  signal SEL_RAM   : std_logic_vector(1 to 4);                      -- RamSelect
  signal RD_RAM    : std_logic;                                      -- Read RAM
  signal WR_RAM    : std_logic;                                     -- Write RAM
  signal ADR_RAM   : std_logic_vector(cAddressRange(1) downto cAddressRange(0));
  signal WDATA_RAM : std_logic_vector(31 downto 0);
  signal RDATA_RAM : std_logic_vector(BusWidth-1 downto 0);
begin
  ------------------------------------------------------------------------------
  lQ_MANUC: process(NRES, CLK)
  begin
    if (NRES='0') then
      Q_MANUC <= '0';
    elsif (falling_edge(CLK)) then
      Q_MANUC <= MANUC;
    end if;
  end process;

  G601: for i in 1 to BusWidth/RamWidth generate
    G602_0: if i<=NumRegs generate
      XRAM : ram
        generic map(
          gRamWidth     => RamWidth,
          gRamDepth     => cRamDepth,
          gAddressWidth => cAddressRange(1) - cAddressRange(0) + 1
        )
        port map(
          CLK   => CLK_RAM,
          NRES  => NRES,
          SEL   => SEL_RAM(i),
          RD    => RD_RAM,
          WR    => WR_RAM,
          ADR   => ADR_RAM,
          WDATA => WDATA_RAM(i*RamWidth-1  downto (i-1)*RamWidth),
          RDATA => RDATA_RAM(i*RamWidth-1  downto (i-1)*RamWidth)
        );
    end generate;
    G602_1: if i>NumRegs generate
      lRDATA_RAM: RDATA_RAM(i*RamWidth-1  downto (i-1)*RamWidth) <=
        (others => '0');
    end generate;
  end generate;
  ------------------------------------------------------------------------------
  P601: process (Q_MANUC, CLK, RD, WR, SEL6, BSEL, ADR, WDATA, WRR, DINR,
                 RDATA_RAM, ADRR) is
  begin
    RDATA6  <= RDATA_RAM;
    SEL_RAM <= (others => '0');
    DOUTR   <= (others => 'X');
    if (Q_MANUC='0') then                                  -- uController access
      if (UseSyncIf=0) then                            -- asynchronous interface
        CLK_RAM <= not(WR);
      else                                              -- synchronous interface
        CLK_RAM <= CLK;
      end if;
      RD_RAM    <= RD and SEL6;
      WR_RAM    <= WR and SEL6;
      ADR_RAM   <= ADR(cAddressRange(1) downto cAddressRange(0));
      WDATA_RAM(WDATA'range) <= WDATA;
      SEL_RAM   <= BSEL;
      if (BusWidth=32 and RamWidth=16) then
        SEL_RAM(2) <= BSEL(3);
      end if;
    else                                                        -- Master access
      CLK_RAM   <= CLK;
      RD_RAM    <= '1';
      WR_RAM    <= WRR;
      ADR_RAM   <= ADRR(cAddressRange(1) downto cAddressRange(0));
      case BusWidth + RamWidth is
        when 8 + 8 =>
          SEL_RAM(1) <= '1';
          WDATA_RAM(7 downto 0) <= DINR;
          DOUTR                 <= RDATA_RAM(7 downto 0);
        when 16 + 16 =>
          SEL_RAM(1) <= '1';
          if (ADRR(0) = '0') then
            WDATA_RAM(7 downto 0)  <= DINR;
            WDATA_RAM(15 downto 8) <= RDATA_RAM(15 downto 8);
            DOUTR                  <= RDATA_RAM(7 downto 0);
          else
            WDATA_RAM(7 downto 0)  <= RDATA_RAM(7 downto 0);
            WDATA_RAM(15 downto 8) <= DINR;
            DOUTR                  <= RDATA_RAM(15 downto 8);
          end if;
        when 32 + 32 =>
          SEL_RAM(1) <= '1';
          if (ADRR(1 downto 0) = "00") then
            WDATA_RAM(7 downto 0)   <= DINR;
            WDATA_RAM(15 downto 8)  <= RDATA_RAM(15 downto 8);
            WDATA_RAM(23 downto 16) <= RDATA_RAM(23 downto 16);
            WDATA_RAM(31 downto 24) <= RDATA_RAM(31 downto 24);
            DOUTR                   <= RDATA_RAM(7 downto 0);
          elsif (ADRR(1 downto 0) = "01") then
            WDATA_RAM(7 downto 0)   <= RDATA_RAM(7 downto 0);
            WDATA_RAM(15 downto 8)  <= DINR;
            WDATA_RAM(23 downto 16) <= RDATA_RAM(23 downto 16);
            WDATA_RAM(31 downto 24) <= RDATA_RAM(31 downto 24);
            DOUTR                   <= RDATA_RAM(15 downto 8);
          elsif (ADRR(1 downto 0) = "10") then
            WDATA_RAM(7 downto 0)   <= RDATA_RAM(7 downto 0);
            WDATA_RAM(15 downto 8)  <= RDATA_RAM(15 downto 8);
            WDATA_RAM(23 downto 16) <= DINR;
            WDATA_RAM(31 downto 24) <= RDATA_RAM(31 downto 24);
            DOUTR                   <= RDATA_RAM(23 downto 16);
          else
            WDATA_RAM(7 downto 0)   <= RDATA_RAM(7 downto 0);
            WDATA_RAM(15 downto 8)  <= RDATA_RAM(15 downto 8);
            WDATA_RAM(23 downto 16) <= RDATA_RAM(23 downto 16);
            WDATA_RAM(31 downto 24) <= DINR;
            DOUTR                   <= RDATA_RAM(31 downto 24);
          end if;
        when 16 + 8 =>
          SEL_RAM(1) <= not(ADRR(0));
          SEL_RAM(2) <=     ADRR(0);
          WDATA_RAM(7 downto 0)   <= DINR;
          WDATA_RAM(15 downto 8)  <= DINR;
          if (ADRR(0) = '0') then
            DOUTR <= RDATA_RAM(7 downto 0);
          else
            DOUTR <= RDATA_RAM(15 downto 8);
          end if;
        when 32 + 16 =>
          SEL_RAM(1) <= not ADRR(1);
          SEL_RAM(2) <=     ADRR(1);
          if (ADRR(0) = '0') then
            WDATA_RAM(7 downto 0)   <= DINR;
            WDATA_RAM(15 downto 8)  <= RDATA_RAM(15 downto 8);
            WDATA_RAM(23 downto 16) <= DINR;
            WDATA_RAM(31 downto 24) <= RDATA_RAM(31 downto 24);
          else
            WDATA_RAM(7 downto 0)   <= RDATA_RAM(7 downto 0);
            WDATA_RAM(15 downto 8)  <= DINR;
            WDATA_RAM(23 downto 16) <= RDATA_RAM(23 downto 16);
            WDATA_RAM(31 downto 24) <= DINR;
          end if;
          if (ADRR(1 downto 0) = "00") then
            DOUTR <= RDATA_RAM(7 downto 0);
          elsif (ADRR(1 downto 0) = "01") then
            DOUTR <= RDATA_RAM(15 downto 8);
          elsif (ADRR(1 downto 0) = "10") then
            DOUTR <= RDATA_RAM(23 downto 16);
          else
            DOUTR <= RDATA_RAM(31 downto 24);
          end if;
        when 32 + 8 =>
          SEL_RAM(1) <= not(ADRR(1)) and not(ADRR(0));
          SEL_RAM(2) <= not(ADRR(1)) and     ADRR(0);
          SEL_RAM(3) <=     ADRR(1)  and not(ADRR(0));
          SEL_RAM(4) <=     ADRR(1)  and     ADRR(0);
          WDATA_RAM(7 downto 0)   <= DINR;
          WDATA_RAM(15 downto 8)  <= DINR;
          WDATA_RAM(23 downto 16) <= DINR;
          WDATA_RAM(31 downto 24) <= DINR;
          if (ADRR(1 downto 0) = "00") then
            DOUTR <= RDATA_RAM(7 downto 0);
          elsif (ADRR(1 downto 0) = "01") then
            DOUTR <= RDATA_RAM(15 downto 8);
          elsif (ADRR(1 downto 0) = "10") then
            DOUTR <= RDATA_RAM(23 downto 16);
          else
            DOUTR <= RDATA_RAM(31 downto 24);
          end if;
        when others =>
          report "Combination BusWidth and RamWidth not allowed"
          severity failure;
      end case;
    end if;
  end process P601;
end syn;
