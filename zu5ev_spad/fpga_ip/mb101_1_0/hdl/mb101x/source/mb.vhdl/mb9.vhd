--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB9
-- Title     : SensDat Ram
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz : Erste Version
-- 050704: Synchrone Speicher von NCLK auf CLK umgestellt. Aenderung in MB2
--         notwendig.
-- 130705: RamWidth neu. Einsatz von FPGA-Ram optimiert
-- 090905: AddressBits von RamWidth abhaengig
-- 301205: AddressBits von BusWidth abhaengig
-- 130106: RAMBANKAR neu
-- Y  Sz : MultiCycleDaten entfernt
-- X  Sz : UseTristate und UseLatch durch UseSyncIf ersetzt
-- X  Sz : BSEL fuer BusWidth=32 und RamWidth=16 korrigiert

library ieee;
use ieee.std_logic_1164.all;

entity mb9 is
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
-- synopsys translate_off
begin
  assert (BusWidth = 8 or BusWidth = 16 or BusWidth = 32)
    report "BusWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (RamWidth = 8 or RamWidth = 16 or RamWidth = 32)
    report "RamWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (RamWidth <= BusWidth)
    report "RamWidth wrong - RamWidth must not be greater BusWidth!"
    severity failure;
  assert (BankCount = 1 or BankCount = 2)
    report "BankCount wrong - allowed only 1 and 2!"
    severity failure;
-- synopsys translate_on
end mb9;

library mb;
use mb.mb.tInteger_vector;
use mb.mb.minimum;
use mb.mb.ld;
use mb.mb_vcomponents.ram;

architecture syn of mb9 is
  ------------------------------------------------------------------------------
  function getAddressRange(
    SlavesPerChannel : integer;
    BusWidth : integer
  ) return tInteger_vector is
    variable vRESULT : tInteger_vector(1 downto 0);
    alias aLow       : integer is vRESULT(0);
    alias aHigh      : integer is vRESULT(1);
  begin
    aLow  := ld(BusWidth / 8);
    aHigh := 2 + ld(SlavesPerChannel);
    return vRESULT;
  end function getAddressRange;
  ------------------------------------------------------------------------------
  constant cAddressRange : tInteger_vector(1 downto 0) :=
    getAddressRange(SlavesPerChannel, BusWidth);
  -- Signals for 2 banks
  signal CLK_RAM1, CLK_RAM2     : std_logic;
  signal SEL_RAM1, SEL_RAM2     : std_logic_vector(1 to 4);
  signal RD_RAM1, RD_RAM2       : std_logic;
  signal WR_RAM1, WR_RAM2       : std_logic;
  signal ADR_RAM1, ADR_RAM2     : std_logic_vector(cAddressRange(1) downto cAddressRange(0));
  signal WDATA_RAM1, WDATA_RAM2 : std_logic_vector(BusWidth-1 downto 0);
  signal RDATA_RAM1, RDATA_RAM2 : std_logic_vector(BusWidth-1 downto 0);
begin

  G901    : for i in 1 to BusWidth/RamWidth generate
    XRAM1 : ram
      generic map(
        gRamWidth               => RamWidth,
        gRamDepth               => 2**(cAddressRange(1) - cAddressRange(0) + 1),
        gAddressWidth           => cAddressRange(1) - cAddressRange(0) + 1,
        gUseRegisteredRamInputs => UseRegisteredRamInputs
      )
      port map(
        CLK   => CLK_RAM1,
        NRES  => NRES,
        SEL   => SEL_RAM1(i),
        RD    => RD_RAM1,
        WR    => WR_RAM1,
        ADR   => ADR_RAM1,
        WDATA => WDATA_RAM1(i*RamWidth-1 downto (i-1)*RamWidth),
        RDATA => RDATA_RAM1(i*RamWidth-1 downto (i-1)*RamWidth)
      );
    G902 : if (BankCount = 2) generate
      XRAM2 : ram
        generic map(
          gRamWidth     => RamWidth,
          gRamDepth     => 2**(cAddressRange(1) - cAddressRange(0) + 1),
          gAddressWidth => cAddressRange(1) - cAddressRange(0) + 1,
          gUseRegisteredRamInputs => UseRegisteredRamInputs
        )
        port map(
          CLK   => CLK_RAM2,
          NRES  => NRES,
          SEL   => SEL_RAM2(i),
          RD    => RD_RAM2,
          WR    => WR_RAM2,
          ADR   => ADR_RAM2,
          WDATA => WDATA_RAM2(i*RamWidth-1 downto (i-1)*RamWidth),
          RDATA => RDATA_RAM2(i*RamWidth-1 downto (i-1)*RamWidth)
        );
    end generate;
  end generate;
  ------------------------------------------------------------------------------
  P901: process (BANKSEL, CLK, RD, WR, SEL9, BSEL, ADR, WDATA, WRS,
                 DINS, ADRS) is
  begin
    SEL_RAM1 <= (others => '0');
    if (BANKSEL = '0') then                         -- uController acces to RAM1
      if (UseSyncIf = 0) then                          -- asynchronous interface
        if (UseRegisteredRamInputs = 0) then
          CLK_RAM1 <= not(WR);
        else
          CLK_RAM1 <= WR or RD;
        end if;
      else                                              -- synchronous interface
        CLK_RAM1 <= CLK;
      end if;
      RD_RAM1    <= RD and SEL9;
      WR_RAM1    <= WR and SEL9;
      ADR_RAM1   <= ADR(cAddressRange(1) downto cAddressRange(0));
      WDATA_RAM1 <= WDATA;
      SEL_RAM1   <= BSEL;
      if (BusWidth=32 and RamWidth=16) then
        SEL_RAM1(2) <= BSEL(3);
      end if;
    else                                                -- Master access to RAM1
      if (UseSyncIf = 0) then                          -- asynchronous interface
        if (UseRegisteredRamInputs = 0) then
          CLK_RAM1 <= CLK;
        else
          CLK_RAM1 <= not(CLK);
        end if;
      else                                              -- synchronous interface
        CLK_RAM1 <= CLK;
      end if;
      RD_RAM1    <= '1';
      WR_RAM1    <= WRS;
      ADR_RAM1   <= ADRS(cAddressRange(1) downto cAddressRange(0));
      case BusWidth + RamWidth is
        when 8 + 8 =>
          SEL_RAM1(1) <= '1';
          WDATA_RAM1 <= DINS;
        when 16 + 16 =>
          SEL_RAM1(1) <= '1';
          WDATA_RAM1 <= DINS;
        when 32 + 32 =>
          SEL_RAM1(1) <= '1';
          WDATA_RAM1 <= DINS;
        when 16 + 8 =>
          SEL_RAM1(1) <= not(ADRS(0));
          SEL_RAM1(2) <=     ADRS(0);
          WDATA_RAM1 <= DINS & DINS;
        when 32 + 16 =>
          SEL_RAM1(1) <= not ADRS(1);
          SEL_RAM1(2) <=     ADRS(1);
          WDATA_RAM1 <= DINS & DINS;
        when 32 + 8 =>
          SEL_RAM1(1) <= not(ADRS(1)) and not(ADRS(0));
          SEL_RAM1(2) <= not(ADRS(1)) and     ADRS(0);
          SEL_RAM1(3) <=     ADRS(1)  and not(ADRS(0));
          SEL_RAM1(4) <=     ADRS(1)  and     ADRS(0);
          WDATA_RAM1 <= DINS & DINS & DINS & DINS;
        when others =>
          report "Combination BusWidth and RamWidth not allowed"
            severity failure;
      end case;
    end if;
  end process P901;
  ------------------------------------------------------------------------------
  G902 : if (BankCount = 2) generate
    P902: process (BANKSEL, CLK, RD, WR, SEL9, BSEL, ADR, WDATA, WRS,
                   DINS, ADRS) is
    begin
      SEL_RAM2 <= (others => '0');
      if (BANKSEL = '1') then                       -- uController acces to RAM2
        if (UseSyncIf = 0) then                        -- asynchronous interface
          if (UseRegisteredRamInputs = 0) then
            CLK_RAM2 <= not(WR);
          else
            CLK_RAM2 <= WR or RD;
          end if;
        else                                            -- synchronous interface
          CLK_RAM2 <= CLK;
        end if;
        RD_RAM2    <= RD and SEL9;
        WR_RAM2    <= WR and SEL9;
        ADR_RAM2   <= ADR(cAddressRange(1) downto cAddressRange(0));
        WDATA_RAM2 <= WDATA;
        SEL_RAM2   <= BSEL;
        if (BusWidth=32 and RamWidth=16) then
          SEL_RAM2(2) <= BSEL(3);
        end if;
      else                                              -- Master access to RAM2
        if (UseSyncIf = 0) then                        -- asynchronous interface
          if (UseRegisteredRamInputs = 0) then
            CLK_RAM2 <= CLK;
          else
            CLK_RAM2 <= not(CLK);
          end if;
        else                                            -- synchronous interface
          CLK_RAM2 <= CLK;
        end if;
        RD_RAM2    <= '1';
        WR_RAM2    <= WRS;
        ADR_RAM2   <= ADRS(cAddressRange(1) downto cAddressRange(0));
        case BusWidth + RamWidth is
          when 8 + 8 =>
            SEL_RAM2(1) <= '1';
            WDATA_RAM2 <= DINS;
          when 16 + 16 =>
            SEL_RAM2(1) <= '1';
            WDATA_RAM2 <= DINS;
          when 32 + 32 =>
            SEL_RAM2(1) <= '1';
            WDATA_RAM2 <= DINS;
          when 16 + 8 =>
            SEL_RAM2(1) <= not(ADRS(0));
            SEL_RAM2(2) <=     ADRS(0);
            WDATA_RAM2 <= DINS & DINS;
          when 32 + 16 =>
            SEL_RAM2(1) <= not ADRS(1);
            SEL_RAM2(2) <=     ADRS(1);
            WDATA_RAM2 <= DINS & DINS;
          when 32 + 8 =>
            SEL_RAM2(1) <= not(ADRS(1)) and not(ADRS(0));
            SEL_RAM2(2) <= not(ADRS(1)) and     ADRS(0);
            SEL_RAM2(3) <=     ADRS(1)  and not(ADRS(0));
            SEL_RAM2(4) <=     ADRS(1)  and     ADRS(0);
            WDATA_RAM2 <= DINS & DINS & DINS & DINS;
          when others =>
            report "Combination BusWidth and RamWidth not allowed"
              severity failure;
        end case;
      end if;
    end process P902;
  end generate;
  ------------------------------------------------------------------------------
  lRDATA9_DOUTS: process (RDATA_RAM1, RDATA_RAM2, BANKSEL, ADRS) is
    variable vDOUTS : std_logic_vector(RDATA_RAM1'range);
  begin
    RDATA9 <= RDATA_RAM1;
    vDOUTS := RDATA_RAM1;
    if (BankCount = 2) then
      if (BANKSEL = '1') then                       -- uController acces to RAM2
        RDATA9 <= RDATA_RAM2;
      else                                              -- Master access to RAM2
        vDOUTS := RDATA_RAM2;
      end if;
    end if;
    case BusWidth + RamWidth is
      when 8 + 8 =>
        DOUTS <= vDOUTS;
      when 16 + 16 =>
        DOUTS <= vDOUTS;
      when 32 + 32 =>
        DOUTS <= vDOUTS;
      when 16 + 8 =>
        if (ADRS(0) = '0') then
          DOUTS <= vDOUTS(7 downto 0);
        else
          DOUTS <= vDOUTS(15 downto 8);
        end if;
      when 32 + 16 =>
        if (ADRS(1) = '0') then
          DOUTS <= vDOUTS(15 downto 0);
        else
          DOUTS <= vDOUTS(31 downto 16);
        end if;
      when 32 + 8 =>
        if (ADRS(1 downto 0) = "00") then
          DOUTS <= vDOUTS(7 downto 0);
        elsif (ADRS(1 downto 0) = "01") then
          DOUTS <= vDOUTS(15 downto 8);
        elsif (ADRS(1 downto 0) = "10") then
          DOUTS <= vDOUTS(23 downto 16);
        else
          DOUTS <= vDOUTS(31 downto 24);
        end if;
      when others =>
        report "Combination BusWidth and RamWidth not allowed"
          severity failure;
    end case;
  end process lRDATA9_DOUTS;
  ------------------------------------------------------------------------------
end syn;
