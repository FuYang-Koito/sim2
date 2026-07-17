--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MBZ501
-- Title     : Input Sample
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- X  Sz : Erste Version
-- X  Sz : MO mit FINISH2 setzen
-- X  Sz 150730 : Multiplexer im Takt ersetzt durch zusaetzliche Speicher
-- -----------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity mbz501 is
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
end mbz501;

architecture syn of mbz501 is

  type tSelSample is array(natural range <>) of integer range 0 to 3;
  type tStorage is record
    MA  : std_logic;                                             -- Latch for MA
    MO  : std_logic;                                             -- Latch for MO
    SL1 : std_logic_vector(3 downto 0);              -- 1. latch (at all phases)
    SL2 : std_logic_vector(3 downto 0);                 -- 2. latch (at phase 3)
  end record;
  type tStorage_NCLK is record            -- Latch with NCLK (Condition: FREQ=0)
    SL1_0 : std_logic;
    SL1_2 : std_logic;
  end record;
  ------------------------------------------------------------------------------
  signal Q       : tStorage;
  signal Q_NCLK  : tStorage_NCLK;
--signal CLK_0_2 : std_logic;                     -- Clock for SL1(0) and SL1(2)
  signal SEL_CLK : std_logic;                     -- Select between Q and Q_NCLK
begin
  ------------------------------------------------------------------------------
--lCLK_0_2 : CLK_0_2 <= NCLK when (FREQ0 = '0' and TE = '0') else
--                      CLK;
  lSEL_CLK : SEL_CLK <= '1' when (FREQ0 = '0' and TE = '0') else
                        '0';
  ------------------------------------------------------------------------------
  lQ_NCLK: process (NCLK, NRES) is
  begin
    if (NRES = '0') then
      Q_NCLK.SL1_0 <= '0';
      Q_NCLK.SL1_2 <= '0';
    elsif (rising_edge(NCLK)) then
      if (SAMPLE(0) = '1') then
        Q_NCLK.SL1_0 <= SL;
      end if;
      if (SAMPLE(2) = '1') then
        Q_NCLK.SL1_2 <= SL;
      end if;
    end if;
  end process ;
  ------------------------------------------------------------------------------
  lQ_CLK: process (CLK, NRES) is
  begin
    if (NRES = '0') then
      Q.SL1(0) <= '0';
      Q.SL1(2) <= '0';
      Q.SL1(1) <= '0';
      Q.SL1(3) <= '0';
    elsif (rising_edge(CLK)) then
      if (SAMPLE(0) = '1') then
        Q.SL1(0) <= SL;
      end if;
      if (SAMPLE(2) = '1') then
        Q.SL1(2) <= SL;
      end if;
      if (SAMPLE(1) = '1') then
        Q.SL1(1) <= SL;
      end if;
      if (SAMPLE(3) = '1') then
        Q.SL1(3) <= SL;
      end if;
    end if;
  end process ;
  ------------------------------------------------------------------------------
  lQ_SL2_SELSAMPLE: process (CLK, NRES) is
  begin
    if (NRES = '0') then
      Q.SL2 <= (others => '0');
    elsif (rising_edge(CLK)) then
      if (SAMPLE(3) = '1') then
        for i in Q.SL2'range loop
          Q.SL2(i) <= Q.SL1(i);
        end loop;
        if (SEL_CLK='1') then
          Q.SL2(0) <= Q_NCLK.SL1_0;
          Q.SL2(2) <= Q_NCLK.SL1_2;
        end if;
      end if;
    end if;
  end process lQ_SL2_SELSAMPLE;
  ------------------------------------------------------------------------------
  lQ_MA: process (CLK, NRES) is
  begin
    if (NRES = '0') then
      Q.MA <= '1';
    elsif (rising_edge(CLK)) then
      if (ENCLK_MA = '1') then
        if (RECEIVE = '1' and FINISH2 = '1') then
          if (CHSEL = '1') then
            Q.MA <= not(CDMSEL);
          else
            Q.MA <= not(CDMOTHERS);
          end if;
        else
          if (CHSEL = '1') then
            Q.MA <= D_MASEL;
          else
            Q.MA <= D_MAOTHERS;
          end if;
        end if;
      end if;
    end if;
  end process lQ_MA;
  ------------------------------------------------------------------------------
  lQ_MO: process (CLK, NRES) is
  begin
    if (NRES = '0') then
      Q.MO <= '1';
    elsif (rising_edge(CLK)) then
      if (SAMPLE(3) = '1') then
        Q.MO <= D_MO or FINISH2;
      end if;
    end if;
  end process lQ_MO;
  ------------------------------------------------------------------------------
  lMA    : MA    <= Q.MA;
  lMO    : MO    <= Q.MO and ENMO;
  lSL2   : SL2   <= Q.SL2;
  lSLSSI : SLSSI <= Q.SL1(3);
end syn;
