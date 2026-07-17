--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB4
-- Title     : SPI-Interface
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
library ieee;
use ieee.std_logic_1164.all;

entity mbz402 is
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
end mbz402;

library ieee;
use ieee.std_logic_arith.all;
library mb;
use mb.mb.all;
architecture syn of mbz402 is
  type Mbz402States is (GetInstruction,                                   -- 000
                        GetReadAddress,                                   -- 001
                        GetWriteAddress,                                  -- 010
                        ReadData,                                         -- 011
                        WriteData,                                        -- 100
                        WriteData0,                                       -- 101
                        S110,                                             -- 110
                        Stop);                                            -- 111
  signal MBZ402STATE : Mbz402States;
  signal BITCOUNT    : std_logic_vector(2 downto 0);
  signal SREG        : std_logic_vector(7 downto 0);
  signal ADR_I       : std_logic_vector(7 downto 0);
  signal MISO_I      : std_logic;
  signal WR_I        : std_logic;
  signal RD_I        : std_logic;
begin

  P401: process(NRES, NCS, TE, SCK)                               -- MBZ402STATE
  begin
    if (NRES = '0' or (NCS = '1' and TE = '0')) then
      MBZ402STATE <= GetInstruction;
    elsif (falling_edge(SCK)) then
      case MBZ402STATE is
        when GetInstruction =>
          if (BITCOUNT = "111") then
            case SREG is
              when cSPI_InstReadData   =>
                MBZ402STATE <= GetReadAddress;
              when cSPI_InstWriteData  =>
                MBZ402STATE <= GetWriteAddress;
              when cSPI_InstReadStatus =>
                MBZ402STATE <= ReadData;
              when cSPI_InstWriteInstr =>
                MBZ402STATE <= WriteData0;
              when cSPI_InstRead0  =>
                MBZ402STATE <= ReadData;
              when cSPI_InstWrite0 =>
                MBZ402STATE <= WriteData0;
              when others =>
                MBZ402STATE <= Stop;
            end case;
          end if;
        when GetReadAddress =>
          if (BITCOUNT = "111") then
            MBZ402STATE <= ReadData;
          end if;
        when GetWriteAddress =>
          if (BITCOUNT = "111") then
            MBZ402STATE <= WriteData0;
          end if;
        when ReadData =>
        when WriteData =>
        when WriteData0 =>
          if (BITCOUNT = "111") then
            MBZ402STATE <= WriteData;
          end if;
        when others =>
          MBZ402STATE <= Stop;
      end case;
    end if;
  end process;

  P402: process(SCK)                                                    -- ADR_I
  begin
    if (rising_edge(SCK)) then
      case MBZ402STATE is
        when GetInstruction =>
          if (BITCOUNT = "101") then
            if (MOSI=cSPI_InstReadStatus(2)) then
              ADR_I <= cSPI_StatusAdr;
            else
              ADR_I <= "00000000";
            end if;
          end if;
          if (    BITCOUNT = "111"
              and SREG(6 downto 0) & MOSI = cSPI_InstWriteInstr) then
            ADR_I <= cSPI_InstrAdr;
          end if;
        when GetReadAddress | GetWriteAddress =>
          if (BITCOUNT = "111") then
            ADR_I <= SREG(6 downto 0) & MOSI;
          end if;
        when ReadData | WriteData =>
          if (BITCOUNT = "001") then
            ADR_I <= unsigned(ADR_I) + 1;
          end if;
        when WriteData0 =>
        when others =>
      end case;
    end if;
  end process;

  P403: process(NRES, NCS, TE, SCK)                                  -- BITCOUNT
  begin
    if (NRES = '0' or (NCS = '1' and TE = '0')) then
      BITCOUNT <= (others => '0');
    elsif (falling_edge(SCK)) then
      BITCOUNT <= unsigned(BITCOUNT) + conv_unsigned(1, BITCOUNT'length);
    end if;
  end process;

  P404: process(SCK)                                                     -- SREG
  begin
    if (rising_edge(SCK)) then
      SREG <= SREG(SREG'high-1 downto 0) & MOSI;
      if (MBZ402STATE = ReadData and BITCOUNT = "000") then
        SREG <= RDATA;
      end if;
    end if;
  end process;

  P405: process(SCK)                                                   -- MISO_I
  begin
    if (falling_edge(SCK)) then
      MISO_I <= SREG(6);
      if (BITCOUNT = "111") then
        MISO_I <= RDATA(7);
      end if;
    end if;
  end process;

  P406: process(NRES, NCS, TE, SCK)                                      -- RD_I
  begin
    if (NRES = '0' and (NCS = '1' and TE = '0')) then
      RD_I <= '0';
    elsif (rising_edge(SCK)) then
      RD_I <= '0';
      if (MBZ402STATE = GetInstruction) then
        RD_I <= '1';
      elsif (MBZ402STATE = GetReadAddress) then
        RD_I <= '1';
      elsif (MBZ402STATE = ReadData) then
        RD_I <= '1';
      end if;
    end if;
  end process;

  P407: process(NRES, NCS, TE, SCK)                                      -- WR_I
  begin
    if (NRES = '0' or (NCS = '1' and TE = '0')) then
      WR_I <= '0';
    elsif (falling_edge(SCK)) then
      WR_I <= '0';
      if (    (MBZ402STATE = WriteData or MBZ402STATE = WriteData0)
          and BITCOUNT = "110") then
        WR_I <= '1';
      end if;
    end if;
  end process;

  S401 : ADR   <= ADR_I;
  S402 : WDATA <= SREG;
  S403 : MISO  <= MISO_I when (MBZ402STATE = ReadData) else
                  '0';
  S404 : NWR   <= WR_I nand SCK;
  S405 : NRD   <= not(RD_I);
  S406 : NOE   <= '0' when (MBZ402STATE = ReadData) else
                  '1';
end syn;
