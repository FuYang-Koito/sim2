--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB5
-- Title     : Channel-Select & Input Sample
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz : Erste Version
-- 240904: Zuweisung MA zusaetzlich von CHSEL abhaengig
-- 120214: CDSSEL und RECCDSALL vom ersten fertigen Kanal.
-- -----------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity mb5 is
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
-- synopsys translate_off
begin
  assert (Slaves >= 1 and Slaves <= 8)
    report "Slaves wrong - allowed only 1..8!"
    severity failure;
  assert (Channels >= 1 and Channels <= 8)
    report "Slaves wrong - allowed only 1..8!"
    severity failure;
-- synopsys translate_on
end mb5;

library ieee;
use ieee.std_logic_arith.all;
library mb;
use mb.mb_vcomponents.mbz501;
use mb.mb.tInteger_vector;
use mb.mb.minimum;

architecture syn of mb5 is

  function scalar_to_vector(A0 : std_logic; LENGTH : natural)
    return std_logic_vector is
      variable RESULT          : std_logic_vector(LENGTH-1 downto 0);
  begin
    for i in RESULT'range loop
      RESULT(i) := A0;
    end loop;
    return RESULT;
  end scalar_to_vector;

  -- returns number of '1' in vector
  function count_one(A0 : std_logic_vector) return natural is
    variable RESULT     : natural range 0 to A0'length;
  begin
    RESULT := 1;                                          -- A0(1) ist immer '1'
    if (A0'length > 1) then
      for i in A0'low+1 to A0'high loop
        if (A0(i) = '1') then
          RESULT := RESULT + 1;
        end if;
      end loop;
    end if;
    return RESULT;
  end function;
  ------------------------------------------------------------------------------
  type tMapping is array(natural range <>) of integer range 1 to Channels;
  signal MAPPING      : tMapping(1 to Channels);
  signal USEDCHANNELS : std_logic_vector(1 to Channels);
  ------------------------------------------------------------------------------
  signal D_MO    : std_logic_vector(1 to Channels);         -- Input of MO latch
  signal FINISH2 : std_logic_vector(1 to Channels);
  signal CHINDEX : integer range 1 to 8;      -- index of lowest selcted channel
  signal SL2     : std_logic_vector(Channels*4-1 downto 0);
  -- Internal signals for SKIPCH -----------------------------------------------
  signal SKIPCH   : std_logic_vector(1 to Channels);
  signal MA_I     : std_logic_vector(1 to Channels);
  signal MO_I     : std_logic_vector(1 to Channels);
  signal SL_I     : std_logic_vector(1 to Channels);
  signal CFGCH1_I : std_logic_vector(1 to Channels);
  signal CFGCH2_I : std_logic_vector(1 to Channels);
begin
  ------------------------------------------------------------------------------
  G501   : for vChannel in 1 to Channels generate
    X501 : mbz501
      port map (
        NRES       => NRES,
        CLK        => CLK,
        NCLK       => NCLK,
        TE         => TE,
        ENMO       => ENMO,
        FREQ0      => FREQ0,
        RECEIVE    => RECEIVE,
        ENCLK_MA   => ENCLK_MA,
        SAMPLE     => SAMPLE,
        D_MASEL    => D_MASEL,
        D_MAOTHERS => D_MAOTHERS,
        CDMSEL     => CDMSEL,
        CDMOTHERS  => CDMOTHERS,
        D_MO       => D_MO(vChannel),
        FINISH2    => FINISH2(vChannel),
        CHSEL      => CHSEL(vChannel),
        SL2        => SL2(vChannel*4-1 downto (vChannel-1)*4),
        SLSSI      => SLSSI(vChannel),
        MA         => MA_I(vChannel),
        MO         => MO_I(vChannel),
        SL         => SL_I(vChannel)
      );
  end generate;
  ------------------------------------------------------------------------------
  lMapping_UsedChannels: process (SLAVELOC) is
    variable vChannelIndex : integer range 1 to Channels;
  begin
    USEDCHANNELS <= (others => '0');
    -- Use always channel 1
    vChannelIndex               := 1;
    MAPPING(vChannelIndex)      <= 1;
    USEDCHANNELS(vChannelIndex) <= '1';
    if (Channels > 1) then
      for vChannel in 2 to Channels loop
        if (SLAVELOC(vChannel) = '0') then
          MAPPING(vChannel) <= vChannelIndex;
        else
          vChannelIndex               := vChannelIndex + 1;
          MAPPING(vChannel)           <= vChannelIndex;
          USEDCHANNELS(vChannelIndex) <= '1';
        end if;
      end loop;
    end if;
  end process lMapping_UsedChannels;
  ------------------------------------------------------------------------------
  lCHINDEX: process(CHSEL, USEDCHANNELS)
  begin
    CHINDEX <= 1;
    for vChannel in Channels downto 1 loop
      if (CHSEL(vChannel) = '1' and USEDCHANNELS(vChannel) = '1') then
        CHINDEX <= vChannel;
      end if;
    end loop;
  end process;
  ------------------------------------------------------------------------------
  lD_MO_FINISH2: process (USEDCHANNELS, MAPPING, MOCTRL, MOS, FINISH) is
    variable vD_MO    : std_logic_vector(1 to Channels);
    variable vFINISH2 : std_logic_vector(1 to Channels);
  begin
    vD_MO    := (others => '1');
    vFINISH2 := (others => '0');
    for vChannel in 1 to Channels loop
      if (USEDCHANNELS(vChannel) = '1') then
        vD_MO(vChannel)    := MOCTRL;
        vFINISH2(vChannel) := FINISH(vChannel);
        for i in 1 to Channels loop
          if (MAPPING(i) = vChannel) then
            vD_MO(vChannel)    := vD_MO(vChannel) or MOS(i);
            vFINISH2(vChannel) := vFINISH2(vChannel) and FINISH(i);
          end if;
        end loop;
      end if;
    end loop;
    D_MO    <= vD_MO;
    FINISH2 <= vFINISH2;
  end process lD_MO_FINISH2;
  ------------------------------------------------------------------------------
  lSLSEL  : SLSEL  <= SL(CHINDEX);
  lENCLKA : ENCLKA <= SAMPLE(3);
  lENCLKS : ENCLKS <= SAMPLE(1);
  ------------------------------------------------------------------------------
  lSLSAMPLE: process(SL2, MAPPING)
  begin
    for vChannel in 1 to Channels loop
      for j in 3 downto 0 loop
        SLSAMPLE((vChannel-1)*4 + j) <= SL2((MAPPING(vChannel)-1)*4 + j);
      end loop;
    end loop;
  end process lSLSAMPLE;
  ------------------------------------------------------------------------------
  lSLALL: process(SL_I, USEDCHANNELS)
    variable vSLAND : std_logic;
    variable vSLOR  : std_logic;
  begin
    vSLAND := '1';
    vSLOR  := '0';
    for vChannel in 1 to Channels loop
      if (USEDCHANNELS(vChannel) = '1') then
        vSLAND := vSLAND and SL_I(vChannel);
        vSLOR  := vSLOR or SL_I(vChannel);
      end if;
    end loop;
    SLALL(1) <= vSLAND;
    SLALL(0) <= vSLOR;
  end process;
  ------------------------------------------------------------------------------
  lCDSSEL_RECCDSALL: process(CDS, RECCDS, CHSEL, CHINDEX, USEDCHANNELS)
    variable vRECCDSALL : std_logic;
    variable vCDSSEL : std_logic;
  begin
    vRECCDSALL := RECCDS(CHINDEX);
    vCDSSEL    := CDS(CHINDEX);
    for vChannel in 1 to Channels loop
      if (CHSEL(vChannel) = '1' and USEDCHANNELS(vChannel) = '1') then
        if (RECCDS(vChannel)='1') then
          vRECCDSALL := RECCDS(vChannel);
          vCDSSEL    := CDS(vChannel);
        end if;
      end if;
    end loop;
    CDSSEL    <= vCDSSEL;
    RECCDSALL <= vRECCDSALL;
  end process;
  ------------------------------------------------------------------------------
  lBISSMOD_SELSSI_SKIPCH: process(CFGCH1, CFGCH2, MAPPING, CFGCH1_I, CFGCH2_I)
  begin
    for vChannel in 1 to Channels loop
      SKIPCH(vChannel)  <= CFGCH1(vChannel) and CFGCH2(vChannel);
      BISSMOD(vChannel) <= CFGCH1_I(MAPPING(vChannel));
      SELSSI(vChannel)  <= CFGCH2_I(MAPPING(vChannel));
    end loop;
  end process lBISSMOD_SELSSI_SKIPCH;
  -- Select external Channels via SKIPCH ---------------------------------------
  ------------------------------------------------------------------------------
  lMA_MO_SL_I_CFGCH1_I_CFGCH2_I: process (MA_I, MO_I, SL,
                                          SKIPCH, CFGCH1, CFGCH2) is
    variable vChannelIndexIntern : integer range 0 to Channels;
  begin
    MA                  <= (others => '1');
    MO                  <= (others => '1');
    SL_I                <= (others => SL(1));
    CFGCH1_I            <= (others => CFGCH1(1));
    CFGCH2_I            <= (others => CFGCH2(1));
    vChannelIndexIntern := 0;
    for vChannelIndexExtern in 1 to Channels loop
      if (SKIPCH(vChannelIndexExtern) = '0') then
        vChannelIndexIntern     := vChannelIndexIntern + 1;
        MA(vChannelIndexExtern) <= MA_I(vChannelIndexIntern);
        MO(vChannelIndexExtern) <= MO_I(vChannelIndexIntern);
        for i in 1 to Channels loop
          if (i>=vChannelIndexIntern) then
            SL_I(i)     <= SL(vChannelIndexExtern);
            CFGCH1_I(i) <= CFGCH1(vChannelIndexExtern);
            CFGCH2_I(i) <= CFGCH2(vChannelIndexExtern);
          end if;
        end loop;
      end if;
    end loop;
  end process lMA_MO_SL_I_CFGCH1_I_CFGCH2_I;
  ------------------------------------------------------------------------------
end syn;
