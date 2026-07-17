--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : RAM
-- Title     : RTL-description of Ram
--------------------------------------------------------------------------------
-- X  Sz : created
-- -----------------------------------------------------------------------------
library ieee;
use ieee.std_logic_arith.all;

architecture syn of ram is
  type   tRam is array (natural range <>) of std_logic_vector(gRamWidth-1 downto 0);
  signal Q_RAM   : tRam(gRamDepth-1 downto 0);
  signal Q_ADR   : std_logic_vector(gAddressWidth-1 downto 0);
  signal Q_WR    : std_logic;
  signal Q_WDATA : std_logic_vector(gRamWidth-1 downto 0);
  signal RDATA_I : std_logic_vector(gRamWidth-1 downto 0);
begin
  ------------------------------------------------------------------------------
  G001_0: if (gUseRegisteredRamInputs = 0) generate
    Q_ADR   <= ADR;
    Q_WR    <= WR;
    Q_WDATA <= WDATA;
  end generate;
  G001_1: if (gUseRegisteredRamInputs = 1) generate
    lQ: process (CLK) is
    begin
      if (rising_edge(CLK)) then
        Q_ADR   <= ADR;
        Q_WR    <= WR;
        Q_WDATA <= WDATA;
      end if;
    end process lQ;
  end generate;
  ------------------------------------------------------------------------------
--  lRAM: process(NRES, CLK)                                     -- writing to RAM
  lRAM: process(CLK)                                     -- writing to RAM
  begin
--    if (NRES = '0') then
--      Q_RAM <= (others => (others => '0'));
--    elsif (rising_edge(CLK)) then
    if (rising_edge(CLK)) then
      if (SEL = '1' and Q_WR = '1') then
        if (conv_integer(unsigned(Q_ADR)) < gRamDepth) then
          Q_RAM(conv_integer(unsigned(Q_ADR))) <= Q_WDATA;
        end if;
      end if;
    end if;
  end process;

  lRDATA : process(Q_RAM, SEL, RD, Q_ADR)                    -- reading from RAM
  begin
    if (    SEL = '1' and RD = '1'
        and conv_integer(unsigned(Q_ADR)) < gRamDepth) then
      RDATA_I <= Q_RAM(conv_integer(unsigned(Q_ADR)));
    else
      RDATA_I <= (others => 'X');
    end if;
  end process;
  ------------------------------------------------------------------------------
  G002_0: if (gUseRegisteredRamOutputs = 0) generate
    RDATA <= RDATA_I;
  end generate;
  G002_1: if (gUseRegisteredRamOutputs = 1) generate
    lRDATA: process (CLK) is
    begin
      if (rising_edge(CLK)) then
        RDATA <= RDATA_I;
      end if;
    end process lRDATA;
  end generate;

end syn;
