--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project  : MB
-- Redesign : X
-- Block    : Package
-- Title    : Types, Constants and Functions
--------------------------------------------------------------------------------
-- IC-Compiler : vcom
--------------------------------------------------------------------------------
-- Date     Red  Edt  Description
-- 05.09.11   0  sz   created
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

package mb is
  ------------------------------------------------------------------------------
  constant MaxSlaves  : natural := 8;                   -- max. number of slaves
  constant CrcbitsReg : natural := 4;            -- CRC-Polynom for Registermode
  ------------------------------------------------------------------------------
  -- DataLength = 4, HD = 3
  constant cCrc3      : std_logic_vector(3 downto 0)  := "1011";
  -- DataLength = 11, HD = 3
  constant cCrc4      : std_logic_vector(4 downto 0)  := "10011";
  -- DataLength = 26, HD = 3
  constant cCrc5      : std_logic_vector(5 downto 0)  := "100101";
  -- DataLength = 57, HD = 3
  constant cCrc6      : std_logic_vector(6 downto 0)  := "1000011";
  -- DataLength = 120, HD = 3
  constant cCrc7      : std_logic_vector(7 downto 0)  := "10001001";
  -- DataLength = 119, HD = 4
  constant cCrc8      : std_logic_vector(8 downto 0)  := "100101111";
  -- DataLength = 135, HD = 6
  constant cCrc16     : std_logic_vector(16 downto 0) := "11001000011011001";
  constant CrcpolyReg : std_logic_vector(CrcbitsReg downto 0) := cCrc4;
  ------------------------------------------------------------------------------
  constant cSPI_InstReadData   : std_logic_vector(7 downto 0) := "00000011";
  constant cSPI_InstWriteData  : std_logic_vector(7 downto 0) := "00000010";
  constant cSPI_InstReadStatus : std_logic_vector(7 downto 0) := "00000101";
  constant cSPI_InstWriteInstr : std_logic_vector(7 downto 0) := "00000111";
  constant cSPI_InstRead0      : std_logic_vector(7 downto 0) := "00001001";
  constant cSPI_InstWrite0     : std_logic_vector(7 downto 0) := "00001011";
  constant cSPI_StatusAdr      : std_logic_vector(7 downto 0) := "11110000";
  constant cSPI_InstrAdr       : std_logic_vector(7 downto 0) := "11110100";
  ------------------------------------------------------------------------------
  type tInteger_vector is array(natural range <>) of integer;
  ------------------------------------------------------------------------------
  function maximum(A0, A1 : integer) return integer;
  function minimum(A0, A1 : integer) return integer;
  function ld(A0 : integer) return natural;
  ------------------------------------------------------------------------------
  function crcrek(
    CRCREG     : std_logic_vector;                           -- Register for CRC
    SIN        : std_logic;                               -- Serial Input (Data)
    CRCPOLY    : std_logic_vector;                   -- CRC-polynom (e.g. 10011)
    CRCLEN     : natural                       -- position of first 1 in CRCPOLY
  ) return std_logic_vector;
  ------------------------------------------------------------------------------
  function crcok (CRCREG : std_logic_vector) return boolean;
  ------------------------------------------------------------------------------
end package;
--------------------------------------------------------------------------------
package body mb is
  ------------------------------------------------------------------------------
  function maximum(A0, A1 : integer) return integer is
  begin
    if (A0>A1) then
      return A0;
    else
      return A1;
    end if;
  end function maximum;
  ------------------------------------------------------------------------------
  function minimum(A0, A1 : integer) return integer is
  begin
    if (A0<A1) then
      return A0;
    else
      return A1;
    end if;
  end function minimum;
  ------------------------------------------------------------------------------
  function ld(A0 : integer) return natural is            -- "Logarithmus Dualis"
  begin
    for i in 0 to integer'high loop
      if (2**i >= A0) then
        return i;
      end if;
    end loop;
  end function ld;
  ------------------------------------------------------------------------------
  function crcrek(
    CRCREG     : std_logic_vector;                           -- Register for CRC
    SIN        : std_logic;                               -- Serial Input (Data)
    CRCPOLY    : std_logic_vector;                   -- CRC-polynom (e.g. 10011)
    CRCLEN     : natural                       -- position of first 1 in CRCPOLY
  ) return std_logic_vector is
    variable vCRCREG  : std_logic_vector(CRCREG'length-1 downto 0);
    variable vCRCPOLY : std_logic_vector(CRCPOLY'length-1 downto 0);
    variable vCRC     : std_logic_vector(CRCREG'length-1 downto 0);
  begin                      -- generate CRC recursive for every new input 'SIN'
  ------------------------------------------------------------------------------
    vCRCREG  := CRCREG;
    vCRCPOLY := CRCPOLY;
    vCRC     := (others => '0');
    ----------------------------------------------------------------------------
    assert (CRCREG'length >= CRCLEN)
      report "CRC-register too short for given polynomlength"
      severity failure;
    assert (vCRCPOLY(0) = '1')
      report "Crc-Polynom incorrect"
      severity failure;
    assert (vCRCPOLY(CRCLEN) = '1')
      report "Crc-Polynom incorrect"
      severity failure;
    ----------------------------------------------------------------------------
    for i in CRCREG'length-1 downto 1 loop                       -- generate CRC
      if (i < CRCLEN) then
        vCRC(i) := vCRCREG(i-1) xor
                   ((vCRCREG(CRCLEN-1) xor SIN) and vCRCPOLY(i));
      end if;
    end loop;
    if (CRCLEN > 0) then
      vCRC(0) := vCRCREG(CRCLEN-1) xor SIN;
    end if;
    ----------------------------------------------------------------------------
    return vCRC;
  end crcrek;
  ------------------------------------------------------------------------------
  function crcok(CRCREG : std_logic_vector) return boolean is
    variable CRCOK      : boolean;                   -- check if CRCREG = "0..0"
  begin
    CRCOK := true;
    for i in CRCREG'range loop
      if (CRCREG(i) /= '0') then
        CRCOK := false;
      end if;
    end loop;
    return CRCOK;
  end crcok;
  ------------------------------------------------------------------------------
end mb;
